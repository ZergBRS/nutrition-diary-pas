import 'package:calorie_diary_lab3/main.dart';
import 'package:calorie_diary_lab3/data/local_store.dart';
import 'package:calorie_diary_lab3/data/models.dart';
import 'package:calorie_diary_lab3/diary_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeStore implements LocalStore {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  testWidgets('Example on compact screen calculates a draft without saving', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = DiaryController(FakeStore())
      ..session = const Session(
        token: 'mock',
        server: 'http://localhost/',
        id: '1',
        email: 'a@example.org',
        name: 'Антон',
      );
    await tester.pumpWidget(DiaryApp(controller: c));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('scan')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Демо без ИИ'));
    await tester.pumpAndSettle();
    expect(find.text('226 ккал'), findsOneWidget);
    expect(find.textContaining('Б 8 г'), findsOneWidget);
    expect(find.textContaining('нет оценки'), findsOneWidget);
    final button = find.text('Проверить и выбрать приём пищи');
    await tester.drag(find.byType(ListView).last, const Offset(0, -510));
    await tester.pumpAndSettle();
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    for (final field in {
      'calories': '226',
      'protein': '8',
      'fat': '6',
      'carbs': '35',
    }.entries) {
      expect(
        tester
            .widget<TextFormField>(find.byKey(Key('food-${field.key}')))
            .controller!
            .text,
        field.value,
      );
    }
    expect(c.entries, isEmpty);
  });
}
