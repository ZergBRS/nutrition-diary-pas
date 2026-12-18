import 'package:calorie_diary_lab3/ui.dart';
import 'package:calorie_diary_lab3/main.dart';
import 'package:calorie_diary_lab3/diary_controller.dart';
import 'package:calorie_diary_lab3/data/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'assistant_test.dart' show FakeStore;

FoodEntry sample(String date) => FoodEntry(
  id: '1',
  name: 'Каша',
  date: date,
  meal: 'Завтрак',
  calories: 226,
  protein: 8,
  fat: 6,
  carbs: 35,
);
void main() {
  test('Include both ends, group meals, exclude unlogged days', () {
    final r = PeriodReport(
      [
        '2024-02-27',
        '2024-02-28',
        '2024-02-28',
        '2024-03-01',
        '2024-03-02',
      ].map(sample),
      DateTime(2024, 2, 28),
      DateTime(2024, 3, 1),
    );
    expect(r.count, 3);
    expect(r.days.length, 2);
    expect(r.totals, [678, 24, 18, 105]);
    expect(r.average, 339);
  });
  test('Empty, single date and reversed boundaries', () {
    final date = DateTime(2026, 1, 1);
    expect(PeriodReport([], date, date).average, isNull);
    expect(PeriodReport([sample('2026-01-01')], date, date).count, 1);
    expect(
      () => PeriodReport([], date, DateTime(2025, 12, 31)),
      throwsArgumentError,
    );
  });
  testWidgets('Choose a range, apply, expand, restore last seven days', (
    t,
  ) async {
    t.view.physicalSize = const Size(375, 812);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = DiaryController(FakeStore())
      ..session = const Session(
        token: 'mock',
        server: 'http://localhost/',
        id: '1',
        email: 'a@example.org',
        name: 'А',
      )
      ..tab = 2
      ..entries = [sample(dateKey(DateTime.now()))];
    await t.pumpWidget(DiaryApp(controller: c));
    await t.pumpAndSettle();
    expect(find.textContaining('1 из 7'), findsOneWidget);
    await t.tap(find.text('Период'));
    await t.pumpAndSettle();
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await t.tap(find.text('Применить'));
    await t.pumpAndSettle();
    expect(c.statisticsRange, isNotNull);
    await t.tap(find.byType(ExpansionTile).first);
    await t.pumpAndSettle();
    expect(find.text('Факт'), findsOneWidget);
    await t.tap(find.text('7 дней'));
    await t.pumpAndSettle();
    expect(c.statisticsRange, isNull);
  });
}
