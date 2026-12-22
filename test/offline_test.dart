import 'dart:convert';
import 'dart:io';
import 'package:calorie_diary_lab3/data/api_client.dart';
import 'package:calorie_diary_lab3/data/local_store.dart';
import 'package:calorie_diary_lab3/data/models.dart';
import 'package:calorie_diary_lab3/data/sync_service.dart';
import 'package:calorie_diary_lab3/diary_controller.dart';
import 'package:calorie_diary_lab3/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'assistant_test.dart' show FakeStore;
import 'local_store_test.dart' show session, first, updated;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test(
    'Guest entries persist separately without a remote queue or requests',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      Future<LocalStore> open() => LocalStore.open(
        factory: databaseFactoryFfi,
        databasePath: '${dir.path}/offline.db',
      );
      final store = await open();
      final c = DiaryController(store)..session = Session.guest;
      c.updateConnection(false);
      await c.save(first);
      await c.saveGoals(const Goals(calories: 1850));
      expect(c.pending, 0);
      expect(c.entries.single.name, first.name);
      await store.close();
      c.dispose();
      final next = await open();
      addTearDown(next.close);
      final local = Session.fromJson(Session.guest.toJson());
      final again = DiaryController(next)..session = local;
      addTearDown(again.dispose);
      await again.reload();
      expect(again.entries.single.name, first.name);
      expect(again.goals.calories, 1850);
      expect(again.canUseAI, isFalse);
      await next.save(session.owner, updated);
      await again.delete(first.id);
      expect(again.entries, isEmpty);
      expect(
        (await next.read(session.owner)).entries.single.name,
        updated.name,
      );
      expect(await next.pending(local.owner), isEmpty);
      final api = ApiClient(
        client: MockClient((_) async => fail('Guest request')),
      );
      await SyncService(next, api).synchronize(local);
      api.close();
    },
  );
  test(
    'Account waits offline then drains the outbox on reconnection',
    () async {
      final db = await LocalStore.open(
        factory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      final calls = <String>[];
      final api = ApiClient(
        client: MockClient((req) async {
          calls.add(req.method);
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
      final c = DiaryController(db, api: api)
        ..session = session
        ..active = false;
      addTearDown(c.dispose);
      c.updateConnection(false);
      await c.save(first);
      await c.sync();
      expect(c.pending, 1);
      expect(calls, isEmpty);
      await expectLater(
        c.authenticate('', '', '', false),
        throwsA(isA<ApiException>()),
      );
      c.updateConnection(true);
      c.markUnreachable();
      expect(c.canUseAI, isFalse);
      await c.sync();
      expect(c.pending, 0);
      expect(calls, ['PUT', 'GET']);
      expect(c.canUseAI, isTrue);
    },
  );
  testWidgets('New install shows account-free entry without internet', (
    t,
  ) async {
    final c = DiaryController(FakeStore())..updateConnection(false);
    await t.pumpWidget(DiaryApp(controller: c));
    await t.pumpAndSettle();
    expect(find.text('Открыть без аккаунта'), findsOneWidget);
    expect(
      t.widget<FilledButton>(find.byKey(const Key('login'))).onPressed,
      isNull,
    );
  });
  testWidgets('Losing network disables AI even in an open conversation', (
    t,
  ) async {
    final c = DiaryController(FakeStore())
      ..session = session
      ..active = false;
    await t.pumpWidget(DiaryApp(controller: c));
    await t.pumpAndSettle();
    await t.tap(find.text('Советы ИИ'));
    await t.pumpAndSettle();
    c.updateConnection(false);
    await t.pumpAndSettle();
    expect(find.text(c.aiNotice), findsOneWidget);
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Спросить'))
          .onPressed,
      isNull,
    );
    Navigator.of(t.element(find.text(c.aiNotice))).pop();
    await t.pumpAndSettle();
    expect(
      t.widget<ButtonStyleButton>(find.byKey(const Key('scan'))).onPressed,
      isNull,
    );
    expect(find.byKey(const Key('add')), findsOneWidget);
    c.updateConnection(true);
    await t.pumpAndSettle();
    expect(
      t.widget<ButtonStyleButton>(find.byKey(const Key('scan'))).onPressed,
      isNotNull,
    );
  });
}
