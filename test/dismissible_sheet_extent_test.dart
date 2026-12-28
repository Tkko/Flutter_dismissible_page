import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _full = DismissibleSheetDetent.fraction(0.9);
const _frame = Duration(milliseconds: 16);

final Finder _finder = find.byKey(_sheet);

// The test screen is 800 x 600.
Rect _rect(WidgetTester tester) => tester.getRect(_finder);

void main() {
  late DismissibleSheetController controller;
  late List<double> heard;

  Future<BuildContext> pumpHome(WidgetTester tester) async {
    controller = DismissibleSheetController();
    addTearDown(controller.dispose);
    heard = [];
    controller.addListener(() => heard.add(controller.extent));
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );
    return tester.element(find.text('Home'));
  }

  /// Runs all animations, and compares the controller with the screen in every
  /// frame in which the sheet is there.
  Future<void> follow(
    WidgetTester tester,
    double Function(Rect rect) visible,
  ) async {
    for (var i = 0; i < 100 && tester.hasRunningAnimations; i++) {
      await tester.pump(_frame);
      if (_finder.evaluate().isEmpty) break;
      final expected = visible(_rect(tester)).clamp(0.0, double.infinity);
      expect(controller.extent, moreOrLessEquals(expected, epsilon: 0.01));
      if (controller.isAttached && heard.isNotEmpty) {
        expect(heard.last, moreOrLessEquals(expected, epsilon: 0.01));
      }
    }
  }

  double fromBottom(Rect rect) => 600 - rect.top;

  for (final (name, detents) in [
    ('without detents', null),
    ('with detents', const [_low, _full]),
  ]) {
    for (final leave in ['pop', 'a tap outside', 'a swipe', 'dismiss']) {
      testWidgets('follows the sheet in and out by $leave, $name',
          (tester) async {
        final home = await pumpHome(tester);
        home.showDismissibleSheet<void>(
          sheetController: controller,
          detents: detents,
          builder: (_, __) =>
              const Material(key: _sheet, child: SizedBox(height: 200)),
        );
        await tester.pump();
        await follow(tester, fromBottom);
        expect(controller.extent, 200);
        // It grew bit by bit, and was never there at once.
        expect(heard.where((extent) => extent > 0 && extent < 190), isNotEmpty);
        expect(heard.first, lessThan(100));

        heard.clear();
        switch (leave) {
          case 'pop':
            Navigator.of(home).pop();
          case 'a tap outside':
            await tester.tapAt(const Offset(400, 20));
          case 'a swipe':
            await tester.flingFrom(
              const Offset(400, 450),
              const Offset(0, 100),
              1500,
            );
          case _:
            controller.dismiss();
        }
        await follow(tester, fromBottom);
        await tester.pumpAndSettle();
        expect(_finder, findsNothing);
        expect(controller.extent, 0);
        expect(heard.last, 0);
        for (var i = 1; i < heard.length; i++) {
          expect(heard[i], lessThanOrEqualTo(heard[i - 1] + 6));
        }
      });
    }
  }

  testWidgets('follows a sheet that closes while it opens', (tester) async {
    final home = await pumpHome(tester);
    home.showDismissibleSheet<void>(
      sheetController: controller,
      builder: (_, __) =>
          const Material(key: _sheet, child: SizedBox(height: 200)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    Navigator.of(home).pop();
    await follow(tester, fromBottom);
    await tester.pumpAndSettle();
    expect(heard.last, 0);
  });

  testWidgets('leaves out the margin, and works at a side', (tester) async {
    final home = await pumpHome(tester);
    home.showDismissibleSheet<void>(
      sheetController: controller,
      side: DismissiblePageSide.start,
      style: const DismissibleSheetStyle(margin: EdgeInsets.all(20)),
      builder: (_, __) =>
          const Material(key: _sheet, child: SizedBox(width: 300)),
    );
    await tester.pump();
    await tester.pumpAndSettle();
    expect(controller.extent, 300);
    Navigator.of(home).pop();
    await tester.pumpAndSettle();
    expect(controller.extent, 0);
  });

  testWidgets('with a margin, follows the edge of the sheet in a drag',
      (tester) async {
    final home = await pumpHome(tester);
    home.showDismissibleSheet<void>(
      sheetController: controller,
      style: const DismissibleSheetStyle(margin: EdgeInsets.all(20)),
      builder: (_, __) =>
          const Material(key: _sheet, child: SizedBox(height: 200)),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(400, 450));
    await gesture.moveBy(const Offset(0, 20));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, 10));
      await tester.pump(_frame);
      expect(controller.extent, moreOrLessEquals(580 - _rect(tester).top));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('is never there at once with heroes', (tester) async {
    final home = await pumpHome(tester);
    home.showDismissibleSheet<void>(
      sheetController: controller,
      enableHeroes: true,
      builder: (_, __) =>
          const Material(key: _sheet, child: SizedBox(height: 200)),
    );
    await tester.pump();
    await tester.pump(_frame);
    expect(heard, everyElement(lessThan(100)));
    await tester.pumpAndSettle();
    expect(controller.extent, 200);
  });

  testWidgets('can rebuild the page of a navigator with pages', (tester) async {
    controller = DismissibleSheetController();
    addTearDown(controller.dispose);
    Widget app({required bool isOpen}) => MaterialApp(
          home: Stack(
            textDirection: TextDirection.ltr,
            children: [
              Navigator(
                onDidRemovePage: (_) {},
                pages: [
                  const MaterialPage<void>(child: Text('Home')),
                  if (isOpen)
                    DismissibleSheetPage<void>(
                      sheetController: controller,
                      transitionDuration: Duration.zero,
                      reverseTransitionDuration: Duration.zero,
                      builder: (_, __) => const Material(
                        key: _sheet,
                        child: SizedBox(height: 200),
                      ),
                    ),
                ],
              ),
              ListenableBuilder(
                listenable: controller,
                builder: (_, __) => Text('${controller.extent}'),
              ),
            ],
          ),
        );
    await tester.pumpWidget(app(isOpen: false));
    await tester.pumpWidget(app(isOpen: true));
    await tester.pumpAndSettle();
    expect(find.text('200.0'), findsOneWidget);
    await tester.pumpWidget(app(isOpen: false));
    await tester.pumpAndSettle();
    expect(find.text('0.0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
