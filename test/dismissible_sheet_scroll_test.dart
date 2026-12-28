import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _full = DismissibleSheetDetent.fraction(0.9);

// The test screen is 800 x 600.
const _lowTop = 400.0;
const _fullTop = 60.0;

const _platforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

final Finder _finder = find.byKey(_sheet);

double _top(WidgetTester tester) => tester.getTopLeft(_finder).dy;

Widget _list(ScrollController controller, {bool reverse = false}) => Material(
      key: _sheet,
      child: Column(
        children: [
          const SizedBox(height: 40, width: double.infinity),
          Expanded(
            child: ListView.builder(
              controller: controller,
              reverse: reverse,
              itemExtent: 50,
              itemCount: 50,
              itemBuilder: (_, index) => Text('Item $index'),
            ),
          ),
        ],
      ),
    );

Future<BuildContext> _pumpHome(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Text('Home'))),
  );
  return tester.element(find.text('Home'));
}

void _setKeyboard(WidgetTester tester, double height) =>
    tester.view.viewInsets = FakeViewPadding(bottom: height * 3);

void main() {
  group('a sheet that changes its size while it leaves gets off-screen', () {
    // Runs until the sheet is gone, and returns how much of it was still
    // visible in its last frame.
    Future<double> leave(
      WidgetTester tester, {
      required void Function(int frame) onFrame,
      double Function()? keyboard,
    }) async {
      var visible = double.infinity;
      for (var i = 0; i < 100 && _finder.evaluate().isNotEmpty; i++) {
        visible = 600 - (keyboard?.call() ?? 0) - _top(tester);
        onFrame(i);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_finder, findsNothing);
      return visible;
    }

    for (final swipe in [true, false]) {
      for (final detents in [
        null,
        const [_full],
      ]) {
        testWidgets(
            'when the keyboard closes, swiped: $swipe, '
            'with detents: ${detents != null}', (tester) async {
          addTearDown(tester.view.reset);
          final home = await _pumpHome(tester);
          final controller = DismissibleSheetController();
          addTearDown(controller.dispose);
          home.showDismissibleSheet<void>(
            sheetController: controller,
            detents: detents,
            builder: (_, c) => _list(c),
          );
          var keyboard = 300.0;
          _setKeyboard(tester, keyboard);
          await tester.pumpAndSettle();
          expect(_top(tester), 0);

          if (swipe) {
            await tester.timedDragFrom(
              const Offset(400, 20),
              const Offset(0, 200),
              const Duration(milliseconds: 200),
            );
          } else {
            controller.dismiss();
          }
          final visible = await leave(
            tester,
            keyboard: () => keyboard,
            onFrame: (_) {
              keyboard = (keyboard - 30).clamp(0, 300);
              _setKeyboard(tester, keyboard);
            },
          );
          expect(visible, lessThan(1));
        });
      }
    }

    testWidgets('when its content grows', (tester) async {
      final home = await _pumpHome(tester);
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      final height = ValueNotifier<double>(200);
      addTearDown(height.dispose);
      home.showDismissibleSheet<void>(
        sheetController: controller,
        builder: (_, __) => ValueListenableBuilder(
          valueListenable: height,
          builder: (_, value, __) =>
              Material(key: _sheet, child: SizedBox(height: value)),
        ),
      );
      await tester.pumpAndSettle();
      controller.dismiss();
      final visible = await leave(
        tester,
        onFrame: (frame) {
          if (frame == 5) height.value = 500;
        },
      );
      expect(visible, lessThan(1));
    });
  });

  group('a scrolled list at a small detent', () {
    late ScrollController list;

    Future<void> open(
      WidgetTester tester, {
      DismissiblePageSide side = DismissiblePageSide.down,
      bool reverse = false,
      double scrolled = 150,
    }) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        side: side,
        detents: const [_low, _full],
        builder: (_, c) => _list(list = c, reverse: reverse),
      );
      await tester.pumpAndSettle();
      list.jumpTo(scrolled);
      await tester.pump();
    }

    testWidgets(
      'scrolls back before a pull closes the sheet',
      (tester) async {
        await open(tester);
        // Too far and too fast for the sheet to stay, if it moved.
        await tester.flingFrom(
          const Offset(400, 450),
          const Offset(0, 140),
          2000,
        );
        await tester.pumpAndSettle();
        expect(_top(tester), _lowTop);
        expect(list.offset, 0);

        await tester.flingFrom(
          const Offset(400, 450),
          const Offset(0, 140),
          2000,
        );
        await tester.pumpAndSettle();
        expect(_finder, findsNothing);
      },
      variant: _platforms,
    );

    testWidgets(
      'stays where it is while a pull up opens the sheet',
      (tester) async {
        await open(tester);
        final gesture = await tester.startGesture(const Offset(400, 500));
        for (var i = 0; i < 20; i++) {
          await gesture.moveBy(const Offset(0, -10));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(_top(tester), inExclusiveRange(_fullTop, _lowTop));
        expect(list.offset, 150);

        // The finger already moves the sheet, so it also moves it back.
        final top = _top(tester);
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(const Offset(0, 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(_top(tester), moreOrLessEquals(top + 100));
        expect(list.offset, 150);
        await gesture.up();
        await tester.pumpAndSettle();
      },
      variant: _platforms,
    );

    testWidgets(
      'scrolls in a reversed list too',
      (tester) async {
        await open(tester, reverse: true);
        await tester.dragFrom(const Offset(400, 450), const Offset(0, 120));
        await tester.pumpAndSettle();
        expect(_top(tester), _lowTop);
        expect(list.offset, greaterThan(150));
      },
      variant: _platforms,
    );

    testWidgets(
      'scrolls in a top sheet too',
      (tester) async {
        await open(tester, side: DismissiblePageSide.up);
        final bottom = tester.getRect(_finder).bottom;
        await tester.dragFrom(const Offset(400, 180), const Offset(0, -120));
        await tester.pumpAndSettle();
        expect(tester.getRect(_finder).bottom, bottom);
        expect(list.offset, greaterThan(150));
      },
      variant: _platforms,
    );

    for (final (name, side, from, pull) in [
      ('reversed list', DismissiblePageSide.down, 450.0, 120.0),
      ('list in a top sheet', DismissiblePageSide.up, 180.0, -120.0),
    ]) {
      testWidgets(
        'scrolls from the start of a $name',
        (tester) async {
          await open(
            tester,
            side: side,
            reverse: side == DismissiblePageSide.down,
            scrolled: 0,
          );
          final rect = tester.getRect(_finder);
          await tester.dragFrom(Offset(400, from), Offset(0, pull));
          await tester.pumpAndSettle();
          expect(tester.getRect(_finder), rect);
          expect(list.offset, greaterThan(50));
        },
        variant: _platforms,
      );
    }
  });

  group('a stretch', () {
    late ScrollController list;

    Future<TestGesture> stretch(
      WidgetTester tester, {
      required double fromEnd,
      List<DismissibleSheetDetent>? detents,
    }) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: detents,
        builder: (_, c) => _list(list = c),
      );
      await tester.pumpAndSettle();
      list.jumpTo(list.position.maxScrollExtent - fromEnd);
      await tester.pump();

      // On the header, so that the list does not scroll.
      final gesture = await tester.startGesture(const Offset(400, 90));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_top(tester), lessThan(_fullTop - 10));
      expect(list.position.extentAfter, 0);
      return gesture;
    }

    for (final fromEnd in [0.0, 10.0]) {
      for (final detents in [
        null,
        const [_full],
      ]) {
        testWidgets(
          'leaves a list $fromEnd from its end where it was, '
          'with detents: ${detents != null}',
          (tester) async {
            final gesture =
                await stretch(tester, fromEnd: fromEnd, detents: detents);
            await gesture.up();
            await tester.pumpAndSettle();
            expect(_top(tester), _fullTop);
            expect(list.position.extentAfter, moreOrLessEquals(fromEnd));
          },
          variant: _platforms,
        );
      }
    }

    testWidgets('does not undo a scroll by code', (tester) async {
      final gesture = await stretch(tester, fromEnd: 0);
      list.jumpTo(100);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(list.offset, 100);
    });
  });
}
