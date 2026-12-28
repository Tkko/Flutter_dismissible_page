import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _full = DismissibleSheetDetent.fraction(0.9);

// The test screen is 800 x 600.
const _lowTop = 400.0;
const _fullTop = 60.0;

final Finder _finder = find.byKey(_sheet);

double _top(WidgetTester tester) => tester.getTopLeft(_finder).dy;

Widget _plainList({String name = 'Item', bool? primary}) => ListView.builder(
      primary: primary,
      itemExtent: 50,
      itemCount: 40,
      itemBuilder: (_, index) => Text('$name $index'),
    );

void main() {
  group('a list without a controller of its own', () {
    testWidgets(
      'moves the sheet',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: DismissibleSheet(
              detents: const [_low, _full],
              builder: (_, __) => Material(key: _sheet, child: _plainList()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.dragFrom(const Offset(400, 500), const Offset(0, -260));
        await tester.pumpAndSettle();
        expect(_top(tester), _fullTop);
        await tester.dragFrom(const Offset(400, 200), const Offset(0, 260));
        await tester.pumpAndSettle();
        expect(_top(tester), _lowTop);
      },
      variant: TargetPlatformVariant.all(),
    );

    testWidgets(
      'works in tabs, with a mouse',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: DismissibleSheet(
              detents: const [_low, _full],
              initialDetent: _full,
              builder: (_, __) => DefaultTabController(
                length: 2,
                child: Material(
                  key: _sheet,
                  child: Column(
                    children: [
                      const TabBar(tabs: [Tab(text: 'A'), Tab(text: 'B')]),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _plainList(name: 'A'),
                            _plainList(name: 'B'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(795, 200));
        addTearDown(mouse.removePointer);

        // Both lists are there while the tabs move.
        await tester.tap(find.text('B'));
        for (var i = 0; i < 10; i++) {
          await mouse.moveTo(Offset(795, 200.0 + i * 5));
          await tester.pump(const Duration(milliseconds: 30));
        }
        await tester.pumpAndSettle();
        await tester.dragFrom(const Offset(400, 300), const Offset(0, 260));
        await tester.pumpAndSettle();
        expect(_top(tester), _lowTop);
      },
      variant: TargetPlatformVariant.all(),
    );
  });

  group('a persistent sheet that left but was not removed', () {
    for (final swipe in [true, false]) {
      testWidgets('comes back with animateTo, swiped: $swipe', (tester) async {
        final controller = DismissibleSheetController();
        addTearDown(controller.dispose);
        var dismissed = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: DismissibleSheet(
              sheetController: controller,
              detents: const [_low, _full],
              onDismissed: () => dismissed++,
              builder: (_, c) => Material(key: _sheet, child: _plainList()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (var i = 1; i <= 2; i++) {
          if (swipe) {
            await tester.dragFrom(const Offset(400, 420), const Offset(0, 170));
          } else {
            controller.dismiss();
          }
          await tester.pump(const Duration(milliseconds: 50));
          // Not while it leaves.
          controller.animateTo(_full);
          await tester.pumpAndSettle();
          expect(dismissed, i);
          expect(_top(tester), greaterThanOrEqualTo(600));

          controller.animateTo(_low);
          await tester.pumpAndSettle();
          expect(_top(tester), _lowTop);
          expect(controller.extent, 200);
        }
      });
    }

    testWidgets('can come back from onDismissed', (tester) async {
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            sheetController: controller,
            detents: const [_low, _full],
            onDismissed: () => controller.animateTo(_low),
            builder: (_, c) => Material(key: _sheet, child: _plainList()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      controller.dismiss();
      await tester.pumpAndSettle();
      expect(_top(tester), _lowTop);
    });
  });

  testWidgets('a closed modal sheet does not come back', (tester) async {
    final controller = DismissibleSheetController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );
    tester.element(find.text('Home')).showDismissibleSheet<void>(
          sheetController: controller,
          detents: const [_low, _full],
          builder: (_, c) => Material(key: _sheet, child: _plainList()),
        );
    await tester.pumpAndSettle();
    controller.dismiss();
    for (var i = 0; i < 60 && controller.isAttached; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (controller.isAttached) controller.animateTo(_full);
    }
    await tester.pumpAndSettle();
    expect(_finder, findsNothing);
  });

  group('without a drag, a small detent', () {
    late DismissibleSheetController controller;

    Future<void> open(
      WidgetTester tester, {
      DismissiblePageSide side = DismissiblePageSide.down,
      bool enableDrag = false,
    }) async {
      controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            side: side,
            enableDrag: enableDrag,
            sheetController: controller,
            detents: const [_low, _full],
            builder: (_, c) => Material(key: _sheet, child: _plainList()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    ScrollPosition position(WidgetTester tester) =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position;

    testWidgets('shows the end of a list', (tester) async {
      await open(tester);
      position(tester).jumpTo(position(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Item 39')).bottom,
        lessThanOrEqualTo(600),
      );
      expect(_top(tester), _lowTop);

      // No row moves on the screen while the sheet opens over the list's end.
      controller.animateTo(_full);
      final row = tester.getTopLeft(find.text('Item 39')).dy;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          tester.getTopLeft(find.text('Item 39')).dy,
          moreOrLessEquals(row, epsilon: 25),
        );
      }
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Item 39')).bottom,
        lessThanOrEqualTo(600),
      );
      expect(position(tester).extentAfter, 0);
    });

    testWidgets('shows the start of a list in a top sheet', (tester) async {
      await open(tester, side: DismissiblePageSide.up);
      expect(tester.getRect(find.text('Item 0')).top, greaterThanOrEqualTo(0));
    });

    testWidgets('keeps its content when a drag is allowed', (tester) async {
      await open(tester);
      position(tester).jumpTo(300);
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            sheetController: controller,
            detents: const [_low, _full],
            builder: (_, c) => Material(key: _sheet, child: _plainList()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(position(tester).pixels, 300);
    });
  });

  testWidgets(
    'a list that does not move the sheet can be refreshed',
    (tester) async {
      var refreshed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            detents: const [_low, _full],
            initialDetent: _full,
            builder: (_, __) => Material(
              key: _sheet,
              child: Column(
                children: [
                  const SizedBox(height: 40, width: double.infinity),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async => refreshed++,
                      child: _plainList(primary: false),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(400, 150), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(refreshed, 1);
      expect(_top(tester), _fullTop);

      await tester.dragFrom(const Offset(400, 80), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(refreshed, 1);
      expect(_top(tester), _lowTop);
    },
    variant: TargetPlatformVariant.mobile(),
  );
}
