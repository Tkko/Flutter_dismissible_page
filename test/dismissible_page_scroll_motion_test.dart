import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<ScrollPosition> pumpPage(
    WidgetTester tester, {
    DismissiblePageMotion motion = const DismissiblePageMotion(),
    ScrollPhysics? physics,
    ScrollController? own,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DismissiblePage(
          onDismissed: () {},
          motion: motion,
          child: Material(
            child: ListView.builder(
              controller: own,
              physics: physics,
              itemExtent: 50,
              itemCount: 200,
              itemBuilder: (_, index) => Text('Item $index'),
            ),
          ),
        ),
      ),
    );
    return tester.state<ScrollableState>(find.byType(Scrollable)).position;
  }

  Future<({double end, double lowest, int time})> fling(
    WidgetTester tester,
    double distance,
    double speed,
  ) async {
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    await tester.fling(find.byType(ListView), Offset(0, distance), speed);
    var time = 0;
    var lowest = position.pixels;
    while (tester.binding.hasScheduledFrame && time < 10000) {
      await tester.pump(const Duration(milliseconds: 5));
      time += 5;
      if (position.pixels < lowest) lowest = position.pixels;
    }
    return (end: position.pixels, lowest: lowest, time: time);
  }

  const platform =
      DismissiblePageMotion(scroll: DismissiblePageScrollMotion.platform());

  testWidgets(
    'a fling goes further than that of the platform, and stops within 3 s',
    (tester) async {
      await pumpPage(tester, motion: platform);
      final before = await fling(tester, -200, 4000);
      await tester.pumpWidget(const SizedBox());
      await pumpPage(tester);
      final after = await fling(tester, -200, 4000);
      expect(after.end, greaterThan(before.end * 1.1));
      expect(after.time, lessThan(3000));
    },
    variant: const TargetPlatformVariant(
      {TargetPlatform.android, TargetPlatform.iOS},
    ),
  );

  testWidgets('a fling bounces at the edge', (tester) async {
    final position = await pumpPage(tester);
    position.jumpTo(300);
    final result = await fling(tester, 100, 4000);
    expect(result.lowest, lessThan(-10));
    expect(result.end, 0);
  });

  testWidgets('platform() keeps the edges of the platform', (tester) async {
    final position = await pumpPage(tester, motion: platform);
    position.jumpTo(300);
    expect((await fling(tester, 100, 4000)).lowest, 0);
  });

  testWidgets('a list keeps its own physics', (tester) async {
    final position =
        await pumpPage(tester, physics: const ClampingScrollPhysics());
    position.jumpTo(300);
    expect((await fling(tester, 100, 4000)).lowest, 0);
  });

  testWidgets('a list with its own controller stays at the edge',
      (tester) async {
    final own = ScrollController(initialScrollOffset: 300);
    addTearDown(own.dispose);
    await pumpPage(tester, own: own);
    expect((await fling(tester, 100, 4000)).lowest, 0);
  });

  testWidgets('can change while the page is open', (tester) async {
    await pumpPage(tester);
    final position = await pumpPage(tester, motion: platform);
    position.jumpTo(300);
    expect((await fling(tester, 100, 4000)).lowest, 0);
  });

  test('has value equality and validates its values', () {
    expect(
      const DismissiblePageMotion(),
      const DismissiblePageMotion(
        scroll: DismissiblePageScrollMotion.fling(friction: 0.011),
      ),
    );
    expect(const DismissiblePageMotion(), isNot(platform));
    expect(
      () => DismissiblePageScrollMotion.fling(friction: 0),
      throwsAssertionError,
    );
  });
}
