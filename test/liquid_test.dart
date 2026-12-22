import 'package:calorie_diary_lab3/data/models.dart';
import 'package:calorie_diary_lab3/diary_controller.dart';
import 'package:calorie_diary_lab3/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'assistant_test.dart' show FakeStore;
import 'statistics_test.dart' show sample;

class _Settings extends FakeStore {
  final tabs = <String>[];
  @override
  Future<void> setSetting(String key, String value) async {
    if (key == 'tab') tabs.add(value);
  }
}

DiaryController _controller() => DiaryController(_Settings())
  ..session = const Session(
    token: 'mock',
    server: 'http://localhost/',
    id: '1',
    email: 'a@example.org',
    name: 'Антон',
  )
  ..entries = [sample(dateKey(DateTime.now()))];

void main() {
  testWidgets(
    'iOS scroll keeps cached layers and list on status-only updates',
    (t) async {
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final c = _controller();
      final meal = sample(c.selectedDate);
      c.entries = List.generate(
        500,
        (i) => FoodEntry.fromJson({...meal.toJson(), 'id': 'meal-$i'}),
      );
      await t.pumpWidget(DiaryApp(controller: c));
      await t.pumpAndSettle();
      expect(find.byType(UiKitView), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      final list = find.byKey(const Key('diary-list'));
      final before = t.widget<ListView>(list);
      final image = t.widget<RawImage>(find.byType(RawImage)).image;
      expect(image?.height, 384);
      await t.fling(list, const Offset(0, -345), 1850);
      await t.pump(const Duration(milliseconds: 50));
      c.active = false;
      c.status = 'Обновление';
      c.updateConnection(true);
      await t.pumpAndSettle();
      expect(find.text('Обновление'), findsOneWidget);
      expect(identical(t.widget<ListView>(list), before), isTrue);
      expect(
        identical(t.widget<RawImage>(find.byType(RawImage)).image, image),
        isTrue,
      );
      expect(find.byKey(const Key('entry-meal-0')), findsNothing);
      expect(find.byKey(const Key('entry-meal-499')), findsNothing);
      await t.tap(find.byKey(const Key('menu')));
      await t.pumpAndSettle();
      expect(find.text('Системное стекло iOS'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  for (final width in [320.0, 430.0]) {
    for (final reduced in [false, true]) {
      testWidgets('Dock and lens on $width px, reduced motion $reduced', (
        t,
      ) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width, 780);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        t.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reduced);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        final c = _controller();
        await t.pumpWidget(DiaryApp(controller: c));
        await t.pumpAndSettle();
        Rect bounds(String key) {
          final f = find.byKey(Key(key));
          return Rect.fromPoints(t.getTopLeft(f), t.getBottomRight(f));
        }

        final dock = bounds('dock-surface'), lens = bounds('lens-glass');
        final finger = await t.startGesture(bounds('tab-diary').center);
        await t.pump(const Duration(milliseconds: 600));
        await t.pump(const Duration(milliseconds: 200));
        final raised = bounds('lens-glass'), panel = bounds('dock-surface');
        expect(panel.height / dock.height, closeTo(reduced ? 1 : 1.11, .01));
        expect(raised.height / lens.height, closeTo(reduced ? 1 : 1.52, .01));
        expect(raised.left, greaterThanOrEqualTo(0));
        final box = t.widget<DecoratedBox>(find.byKey(const Key('lens-glass')));
        final gradient =
            (box.decoration as BoxDecoration).gradient as LinearGradient;
        expect(gradient.colors.first.a, reduced ? equals(1.0) : lessThan(1.0));
        await finger.moveTo(bounds('tab-stats').center);
        await t.pump();
        expect(bounds('lens-glass').right, lessThanOrEqualTo(width));
        expect(c.tab, 0);
        await finger.up();
        await t.pumpAndSettle();
        expect(c.tab, 2);
        expect(bounds('lens-glass').height, closeTo(lens.height, .01));
        expect(bounds('dock-surface'), dock);
      });
    }
  }

  testWidgets('Hold previews continuously, then commits only on release', (
    t,
  ) async {
    final c = _controller();
    final store = c.store as _Settings;
    await t.pumpWidget(DiaryApp(controller: c));
    await t.pumpAndSettle();
    Offset center(String id) => t.getCenter(find.byKey(Key('tab-$id')));
    final left = center('diary'),
        middle = center('history'),
        right = center('stats');
    final finger = await t.startGesture(left);
    await t.pump(const Duration(milliseconds: 600));
    final between = Offset.lerp(left, middle, .68)!;
    await finger.moveTo(between);
    await t.pump();
    expect(center('lens').dx, closeTo(between.dx, 1));
    await finger.moveTo(right);
    await t.pump();
    expect(center('lens').dx, closeTo(right.dx, 1));
    expect(c.tab, 0);
    expect(store.tabs, isEmpty);
    await finger.up();
    await t.pumpAndSettle();
    expect(c.tab, 2);
    expect(store.tabs, ['2']);
    expect(find.byKey(const Key('choose-period')), findsOneWidget);
    final reverse = await t.startGesture(right);
    await reverse.moveTo(middle);
    await t.pump();
    await reverse.moveTo(left - const Offset(50, 0));
    await t.pump();
    expect(center('lens').dx, closeTo(left.dx, 1));
    await reverse.up();
    await t.pumpAndSettle();
    expect(store.tabs, ['2', '0']);
  });

  testWidgets('Interrupted and abandoned slides return to the active tab', (
    t,
  ) async {
    final c = _controller();
    await t.pumpWidget(DiaryApp(controller: c));
    await t.pumpAndSettle();
    Offset center(String id) => t.getCenter(find.byKey(Key('tab-$id')));
    for (final hold in [false, true]) {
      final gesture = await t.startGesture(center('diary'));
      if (hold) await t.pump(const Duration(milliseconds: 600));
      await gesture.moveTo(center('history'));
      await t.pump();
      await gesture.moveTo(center('stats'));
      await t.pump();
      expect(center('lens').dx, closeTo(center('stats').dx, 1));
      await gesture.cancel();
      await t.pumpAndSettle();
      expect(center('lens').dx, closeTo(center('diary').dx, 1));
    }
    final finger = await t.startGesture(center('history'));
    await t.pump(const Duration(milliseconds: 600));
    await finger.moveTo(center('stats') - const Offset(0, 120));
    await finger.up();
    await t.pumpAndSettle();
    expect(c.tab, 0);
    expect((c.store as _Settings).tabs, isEmpty);
    await t.tap(find.byKey(const Key('tab-history')));
    await t.pumpAndSettle();
    expect(c.tab, 1);
  });

  test('A reload invalidates history, date order and daily totals', () {
    final c = _controller()
      ..entries = [
        sample('2025-01-01'),
        sample('2025-02-01'),
        sample('2025-01-01'),
      ];
    expect(c.dates, ['2025-02-01', '2025-01-01']);
    expect(c.entriesByDay['2025-01-01'], hasLength(2));
    expect(identical(c.entriesByDay, c.entriesByDay), isTrue);
    c.entries = [];
    expect(c.dates, isEmpty);
    expect(c.entriesByDay, isEmpty);
  });

  testWidgets('History builds only visible days and long periods skip gaps', (
    t,
  ) async {
    final c = _controller()
      ..entries = List.generate(
        1200,
        (i) => sample(dateKey(DateTime(2010, 1, 1 + i))),
      )
      ..tab = 1;
    await t.pumpWidget(DiaryApp(controller: c));
    await t.pumpAndSettle();
    expect(find.text('1 января 2010'), findsNothing);
    expect(find.text('ккал').evaluate().length, inInclusiveRange(1, 20));
    c.statisticsRange = (DateTime(2013, 4, 14), DateTime(2026, 1, 1));
    await t.tap(find.byKey(const Key('tab-stats')));
    await t.pumpAndSettle();
    expect(find.textContaining('Дней с записями: 1 из'), findsOneWidget);
    expect(find.byType(ExpansionTile), findsOneWidget);
    expect(find.textContaining('14.04.2013   ·'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('Compact navigation and meal editing, dark = $dark', (t) async {
      t.view.physicalSize = const Size(320, 680);
      t.view.devicePixelRatio = 1;
      final dispatcher = t.platformDispatcher;
      dispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      dispatcher.textScaleFactorTestValue = dark ? 1.5 : 1;
      dispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: dark,
        highContrast: dark,
      );
      addTearDown(() {
        t.view.reset();
        dispatcher.clearAllTestValues();
      });
      final c = _controller();
      await t.pumpWidget(DiaryApp(controller: c));
      await t.pumpAndSettle();
      final nav = find.byKey(const Key('tab-diary'));
      expect(
        Theme.of(t.element(nav)).brightness,
        dark ? Brightness.dark : Brightness.light,
      );
      expect(find.byType(BackdropFilter), dark ? findsNothing : findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('day-calories'))).data, '226');
      await t.tap(find.byKey(const Key('tab-history')));
      await t.pumpAndSettle();
      expect(c.tab, 1);
      expect(find.text('История питания'), findsOneWidget);
      await t.tap(find.byKey(const Key('tab-stats')));
      await t.pumpAndSettle();
      expect(find.textContaining('1 из 7'), findsOneWidget);
      await t.tap(nav);
      await t.pumpAndSettle();
      await t.drag(find.byKey(const Key('diary-list')), const Offset(0, -400));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('entry-1')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('food-name')), findsOneWidget);
    });
  }
}
