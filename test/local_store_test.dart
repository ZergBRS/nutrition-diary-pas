import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:calorie_diary_lab3/data/api_client.dart';
import 'package:calorie_diary_lab3/data/local_store.dart';
import 'package:calorie_diary_lab3/data/models.dart';
import 'package:calorie_diary_lab3/data/sync_service.dart';

const first = FoodEntry(
  id: 'food-1',
  name: 'Яблоко',
  date: '2026-11-12',
  meal: 'Перекус',
  calories: 95,
  protein: 1,
  fat: 0,
  carbs: 25,
);
const updated = FoodEntry(
  id: 'food-1',
  name: 'Два яблока',
  date: '2026-11-12',
  meal: 'Перекус',
  calories: 190,
  protein: 2,
  fat: 0,
  carbs: 50,
);
const session = Session(
  token: 'test-token',
  server: 'http://localhost:3001/',
  id: 'alice',
  email: 'a@b.ru',
  name: 'Alice',
);
void main() {
  sqfliteFfiInit();
  late Directory directory;
  late LocalStore store;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('diary-test-');
    store = await LocalStore.open(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/diary.db',
    );
  });
  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });
  test('merge skips unchanged rows and applies updates and removals', () async {
    const saved = DiarySnapshot([first], Goals());
    Future<int> writes() async =>
        (await store.db.rawQuery('SELECT total_changes() AS n')).first['n']
            as int;
    await store.merge('alice', saved);
    final original = await writes();
    await store.merge('alice', saved);
    expect(await writes(), original);
    await store.merge('alice', const DiarySnapshot([updated], Goals()));
    expect(await writes(), original + 1);
    expect(
      (await store.read('alice')).entries.single.calories,
      updated.calories,
    );
    await store.merge('alice', const DiarySnapshot([], Goals()));
    expect(await writes(), original + 2);
    expect((await store.read('alice')).entries, isEmpty);
  });
  test(
    'shared connection serializes worker and foreground transactions',
    () async {
      final worker = await LocalStore.open(
        factory: databaseFactoryFfi,
        databasePath: '${directory.path}/diary.db',
      );
      await Future.wait([
        worker.save('alice', first),
        store.saveGoals('alice', const Goals(calories: 2400)),
        store.setSetting('tab', '2'),
      ]);
      expect((await store.read('alice')).entries.single.name, 'Яблоко');
      expect((await store.read('alice')).goals.calories, 2400);
      expect(await store.pending('alice'), hasLength(2));
      expect(await store.setting('tab'), '2');
      // The shared connection belongs to the application; only tearDown closes it.
    },
  );
  test('iOS worker closing leaves foreground meal saves available', () async {
    final worker = await LocalStore.open(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/diary.db',
      privateConnection: true,
    );
    await worker.read('alice');
    await worker.close();
    expect(store.db.isOpen, isTrue);
    const breakfast = FoodEntry(
      id: 'b1',
      name: 'Завтрак',
      date: '2026-12-17',
      meal: 'Завтрак',
      calories: 87,
      protein: 6,
      fat: 6,
      carbs: 7,
    );
    await store.save('alice', breakfast);
    expect(
      (await store.read('alice')).entries.single.toJson(),
      breakfast.toJson(),
    );
    expect(await store.pending('alice'), hasLength(1));
  });
  test('committed data and immutable FIFO operations survive reopen', () async {
    await store.save('alice', first);
    await store.save('alice', updated);
    await store.delete('alice', first.id);
    final queue = await store.pending('alice');
    expect(queue.map((e) => e.kind), ['upsert', 'upsert', 'delete']);
    expect(queue.map((e) => e.opId).toSet().length, 3);
    expect(jsonDecode(queue[0].body)['calories'], 95);
    expect(jsonDecode(queue[1].body)['calories'], 190);
    await store.close();
    store = await LocalStore.open(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/diary.db',
    );
    expect(await store.pending('alice'), hasLength(3));
    expect((await store.read('alice')).entries, isEmpty);
  });
  test(
    'merge preserves pending edits, deletes and goals; isolates accounts',
    () async {
      await store.save('alice', updated);
      await store.saveGoals('alice', const Goals(calories: 2400));
      await store.save('bob', first);
      await store.merge('alice', const DiarySnapshot([first], Goals()));
      expect((await store.read('alice')).entries.single.name, 'Два яблока');
      expect((await store.read('alice')).goals.calories, 2400);
      await store.delete('alice', first.id);
      await store.merge('alice', const DiarySnapshot([first], Goals()));
      expect((await store.read('alice')).entries, isEmpty);
      expect((await store.read('bob')).entries.single.name, 'Яблоко');
    },
  );
  test(
    'retry preserves operation and idempotency key after failed HTTP request',
    () async {
      await store.save(session.owner, first);
      final keys = <String>[];
      var fail = true;
      final api = ApiClient(
        client: MockClient((req) async {
          if (req.method == 'PUT') {
            keys.add(req.headers['Idempotency-Key']!);
            if (fail) return http.Response('{"error":"temporary"}', 503);
            return http.Response('{}', 200);
          }
          return http.Response(
            jsonEncode({
              'entries': [first.toJson()],
              'goals': const Goals().toJson(),
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final sync = SyncService(store, api);
      await expectLater(
        sync.synchronize(session),
        throwsA(isA<ApiException>()),
      );
      expect(await store.pending(session.owner), hasLength(1));
      fail = false;
      await sync.synchronize(session);
      expect(keys, hasLength(2));
      expect(keys[0], keys[1]);
      expect(await store.pending(session.owner), isEmpty);
      api.close();
    },
  );
  test('local edit during GET survives remote snapshot', () async {
    var edit = true;
    final api = ApiClient(
      client: MockClient((req) async {
        if (req.method == 'GET') {
          if (edit) {
            edit = false;
            await store.save(session.owner, updated);
          }
          return http.Response(
            jsonEncode({
              'entries': [first.toJson()],
              'goals': const Goals().toJson(),
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 200);
      }),
    );
    await SyncService(store, api).synchronize(session);
    expect((await store.read(session.owner)).entries.single.name, 'Два яблока');
    expect(await store.pending(session.owner), hasLength(1));
    api.close();
  });
}
