import 'package:calorie_diary_lab3/main.dart';
import 'package:calorie_diary_lab3/nutrition.dart';
import 'package:calorie_diary_lab3/data/local_store.dart';
import 'package:calorie_diary_lab3/data/models.dart';
import 'package:calorie_diary_lab3/diary_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store implements LocalStore {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Controller extends DiaryController {
  _Controller() : super(_Store()) {
    session = const Session(
      token: 'mock',
      server: 'http://localhost/',
      id: '1',
      email: 'demo@example.test',
      name: 'Гость',
    );
    onboarding = true;
  }
  Goals? saved;
  @override
  Future<void> finishWelcome(Goals? target, Map<String, dynamic> values) async {
    saved = target;
    profile = values;
    onboarding = false;
    notifyListeners();
  }
}

void main() {
  test('Estimate, adult boundaries and non-finite numbers', () {
    NutritionPlan calc({int age = 23, double weight = 74, int weekly = 1}) =>
        NutritionPlan.calculate(
          age: age,
          height: 178,
          weight: weight,
          male: true,
          daily: 0,
          weekly: weekly,
        );
    final p = calc();
    expect(p.resting, 1742.5);
    expect(p.goals.calories, 2610);
    expect(p.goals.protein, 98);
    expect(p.goals.fat, 87);
    expect(p.goals.carbs, 359);
    expect(calc(weekly: 0).goals.calories, lessThan(2610));
    for (final a in [18, 79]) {
      expect(() => calc(age: a), throwsFormatException);
    }
    expect(() => calc(weight: double.nan), throwsFormatException);
  });
  for (final mode in ['save', 'manual', 'skip', 'remember', 'adjust']) {
    testWidgets('Welcome flow $mode', (t) async {
      t.view.physicalSize = const Size(360, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final c = _Controller();
      await t.pumpWidget(DiaryApp(controller: c));
      await t.pumpAndSettle();
      Future<void> press(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> tap(String text) => press(find.text(text));
      Future<void> next() => press(find.byKey(const Key('setup-next')));
      if (mode == 'skip') {
        await tap('Позже');
        expect(c.saved, isNull);
      } else if (mode == 'manual') {
        await tap('Ввести нормы вручную');
        await t.enterText(find.byKey(const Key('Энергия')), '2050');
        await next();
        expect(c.saved!.calories, 2050);
      } else {
        await tap('Подставить учебный пример');
        await next();
        await tap('В основном сижу');
        await tap('1–3');
        await tap('Силовые');
        await next();
        expect(find.text('2610 ккал'), findsOneWidget);
        expect(c.saved, isNull);
        if (mode == 'remember') {
          await tap('Запомнить анкету');
        }
        if (mode == 'adjust') {
          await tap('Изменить вручную');
          await t.enterText(find.byKey(const Key('Энергия')), '2500');
        }
        await next();
        expect(c.saved!.calories, mode == 'adjust' ? 2500 : 2610);
        expect(c.profile.containsKey('weight'), mode == 'remember');
        expect(c.nickname, 'Антон');
      }
      expect(c.onboarding, isFalse);
      expect(find.byKey(const Key('tab-diary')), findsOneWidget);
    });
  }
}
