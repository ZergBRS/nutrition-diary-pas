import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:uuid/uuid.dart';
import 'package:calorie_diary_lab3/main.dart' as app;
import 'package:calorie_diary_lab3/data/api_client.dart';
import 'package:calorie_diary_lab3/data/models.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'complete diary flow including offline recovery and independent client',
    (tester) async {
      Future<void> waitFor(
        bool Function() condition, {
        int seconds = 25,
      }) async {
        final until = DateTime.now().add(Duration(seconds: seconds));
        while (!condition() && DateTime.now().isBefore(until)) {
          await tester.pump(const Duration(milliseconds: 200));
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        expect(condition(), isTrue);
      }

      Future<void> tap(String key) async {
        final finder = find.byKey(Key(key));
        for (var i = 0; finder.evaluate().isEmpty && i < 8; i++) {
          await tester.drag(find.byType(ListView).last, const Offset(0, -180));
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
        if (key == 'save-food') {
          await waitFor(
            () => find.byKey(const Key('save-food')).evaluate().isEmpty,
          );
        }
      }

      Future<void> shot(String name) async {
        await tester.pumpAndSettle();
        await binding.takeScreenshot(name);
        debugPrint('LAB3 screenshot $name');
      }

      Future<void> fill(String key, String value) async {
        final f = find.byKey(Key(key));
        for (var i = 0; f.evaluate().isEmpty && i < 8; i++) {
          await tester.drag(find.byType(ListView).last, const Offset(0, -180));
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(f);
        await tester.enterText(f, value);
        await tester.pumpAndSettle();
      }

      // This test uses the disposable demo account and resets its fixture.
      final fixture = ApiClient();
      final fs = await fixture.authenticate(
        'http://10.0.2.2:3001/',
        'demo@lab.local',
        'Diary2026',
        '',
        false,
      );
      for (final entry in (await fixture.load(fs)).entries) {
        await fixture.request(
          fs.server,
          'DELETE',
          'entries/${entry.id}',
          token: fs.token,
          key: const Uuid().v4(),
        );
      }
      final today = dateKey(DateTime.now());
      for (final values in [
        ['Овсяная каша с бананом', 'Завтрак', 340, 12, 8, 55],
        ['Курица с рисом', 'Обед', 520, 42, 12, 61],
        ['Греческий йогурт', 'Перекус', 150, 15, 5, 12],
      ]) {
        final entry = FoodEntry(
          id: const Uuid().v4(),
          name: values[0] as String,
          meal: values[1] as String,
          date: today,
          calories: (values[2] as num).toDouble(),
          protein: (values[3] as num).toDouble(),
          fat: (values[4] as num).toDouble(),
          carbs: (values[5] as num).toDouble(),
        );
        await fixture.request(
          fs.server,
          'PUT',
          'entries/${entry.id}',
          token: fs.token,
          key: const Uuid().v4(),
          body: jsonEncode(entry.toJson()),
        );
      }
      await fixture.request(
        fs.server,
        'PUT',
        'goals',
        token: fs.token,
        key: const Uuid().v4(),
        body: jsonEncode(const Goals().toJson()),
      );
      await fixture.request(
        fs.server,
        'DELETE',
        'auth/logout',
        token: fs.token,
      );
      fixture.close();
      await app.main();
      if (app.diary.session != null) await app.diary.logout();
      await app.diary.selectDate(today);
      await app.diary.selectTab(0);
      await tester.pumpAndSettle();
      await binding.convertFlutterSurfaceToImage();
      await tester.pump();
      await shot('01-login');
      await tap('demo');
      await waitFor(
        () =>
            app.diary.session != null &&
            !app.diary.syncing &&
            app.diary.entries.length >= 3,
      );
      await shot('02-diary');
      await tap('add');
      await fill('food-name', 'Творог с ягодами');
      await fill('food-calories', '210');
      await fill('food-protein', '24');
      await fill('food-fat', '5');
      await fill('food-carbs', '17');
      // Hide the keyboard and show all form controls for the screenshot.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -180));
      await tester.pumpAndSettle();
      await shot('03-entry-form');
      await tap('save-food');
      await waitFor(
        () =>
            app.diary.entries.any((e) => e.name == 'Творог с ягодами') &&
            app.diary.pending == 0 &&
            !app.diary.syncing,
      );
      final added = app.diary.entries.singleWhere(
        (e) => e.name == 'Творог с ягодами',
      );
      expect(added.calories, 210);
      await tester.scrollUntilVisible(
        find.byKey(Key('entry-${added.id}')),
        180,
        scrollable: find.byType(Scrollable).last,
      );
      await tap('entry-${added.id}');
      await fill('food-calories', '225,5');
      await tap('save-food');
      await waitFor(() => app.diary.pending == 0 && !app.diary.syncing);
      expect(
        app.diary.entries.singleWhere((e) => e.id == added.id).calories,
        225.5,
      );
      await tap('tab-history');
      await shot('04-history');
      await tap('tab-stats');
      await shot('05-statistics');
      await tap('menu');
      await tester.tap(find.text('Дневные нормы'));
      await tester.pumpAndSettle();
      await fill('goal-0', '2400');
      await shot('06-goals');
      await tap('save-goals');
      await waitFor(
        () =>
            app.diary.goals.calories == 2400 &&
            app.diary.pending == 0 &&
            !app.diary.syncing,
      );
      expect(app.diary.goals.calories, 2400);
      await tap('tab-diary');
      // Host control channel is forwarded by adb and stays available offline.
      await http.get(Uri.parse('http://127.0.0.1:3002/offline'));
      await waitFor(() => !app.diary.realtime);
      await shot('checkpoint-offline');
      await tap('add');
      await fill('food-name', 'Яблоко без сети');
      await fill('food-calories', '95');
      await fill('food-protein', '0,5');
      await fill('food-fat', '0,3');
      await fill('food-carbs', '25');
      await tap('save-food');
      await waitFor(
        () => app.diary.pending > 0 && !app.diary.syncing,
        seconds: 30,
      );
      final offline = app.diary.entries.singleWhere(
        (e) => e.name == 'Яблоко без сети',
      );
      expect(offline.calories, 95);
      await tester.drag(
        find.byKey(const Key('diary-list')),
        const Offset(0, 1000),
      );
      await tester.pumpAndSettle();
      // Capture a real disconnected state, then restore connectivity over adb.
      await shot('07-offline');
      await http.get(Uri.parse('http://127.0.0.1:3002/online'));
      await app.diary.sync();
      await waitFor(
        () => app.diary.pending == 0 && !app.diary.syncing,
        seconds: 45,
      );
      final independent = ApiClient();
      final s = app.diary.session!;
      expect(
        (await independent.load(s)).entries.any((e) => e.id == offline.id),
        isTrue,
      );
      await shot('08-restored');
      await waitFor(() => app.diary.realtime);
      final remote = FoodEntry(
        id: const Uuid().v4(),
        name: 'С другого устройства',
        date: app.diary.selectedDate,
        meal: 'Ужин',
        calories: 180,
        protein: 12,
        fat: 4,
        carbs: 24,
      );
      final timer = Stopwatch()..start();
      await independent.request(
        s.server,
        'PUT',
        'entries/${remote.id}',
        token: s.token,
        key: const Uuid().v4(),
        body: jsonEncode(remote.toJson()),
      );
      await waitFor(
        () => app.diary.entries.any((e) => e.id == remote.id),
        seconds: 5,
      );
      expect(timer.elapsed.inSeconds, lessThan(6));
      await tester.scrollUntilVisible(
        find.byKey(Key('entry-${remote.id}')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await shot('09-realtime');
      // Verify deletion in both client and independent server view.
      await tester.scrollUntilVisible(
        find.byKey(Key('entry-${offline.id}')),
        -180,
        scrollable: find.byType(Scrollable).last,
      );
      await tap('entry-${offline.id}');
      await tap('delete');
      await tap('confirm-delete');
      await waitFor(() => app.diary.pending == 0 && !app.diary.syncing);
      expect(
        (await independent.load(s)).entries.any((e) => e.id == offline.id),
        isFalse,
      );
      await independent.request(
        s.server,
        'DELETE',
        'entries/${remote.id}',
        token: s.token,
        key: const Uuid().v4(),
      );
      independent.close();
      // Registration, logout and account data isolation.
      await tap('menu');
      await tester.tap(find.text('Выйти из аккаунта'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Выйти'));
      await tester.pumpAndSettle();
      await waitFor(() => app.diary.session == null);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Регистрация'));
      await tester.pumpAndSettle();

      await fill(
        'email',
        'flutter-${DateTime.now().millisecondsSinceEpoch}@lab.local',
      );
      await fill('password', 'Diary2026');
      await tap('login');
      await waitFor(() => app.diary.session != null && !app.diary.syncing);
      expect(app.diary.entries, isEmpty);
      expect(app.diary.goals.calories, 2200);
      expect(app.diary.onboarding, isTrue);
      await tap('skip-welcome');
      await waitFor(() => !app.diary.onboarding);
      await app.diary.logout();
      await tester.pumpAndSettle();
      await tap('demo');
      await waitFor(() => app.diary.entries.isNotEmpty && !app.diary.syncing);
      expect(app.diary.entries.any((e) => e.id == added.id), isTrue);
    },
  );
}
