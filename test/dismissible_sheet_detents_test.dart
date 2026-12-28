import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _half = DismissibleSheetDetent.fraction(0.5);
const _full = DismissibleSheetDetent.fraction(0.9);
const _all = [_half, _low, _full];

// The test screen is 800 x 600.
const _lowTop = 400.0;
const _halfTop = 300.0;
const _fullTop = 60.0;

Widget _list(ScrollController controller) => Material(
      key: _sheet,
      child: ListView.builder(
        controller: controller,
        itemExtent: 50,
        itemCount: 50,
        itemBuilder: (_, index) => Text('Item $index'),
      ),
    );

Rect _rect(WidgetTester tester) => tester.getRect(find.byKey(_sheet));
double _top(WidgetTester tester) => _rect(tester).top;

// Moves slowly, so that the release has no speed.
Future<TestGesture> _drag(
  WidgetTester tester,
  Offset from,
  Offset by, {
  int steps = 20,
}) async {
  final gesture = await tester.startGesture(from);
  for (var i = 0; i < steps; i++) {
    await gesture.moveBy(by / steps.toDouble());
    await tester.pump(const Duration(milliseconds: 16));
  }
  return gesture;
}

Future<void> _release(WidgetTester tester, TestGesture gesture) async {
  await gesture.up();
  await tester.pumpAndSettle();
}

Future<BuildContext> _pumpHome(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Text('Home'))),
  );
  return tester.element(find.text('Home'));
}

double _barrierAlpha(WidgetTester tester) =>
    tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).last.color!.a;

void main() {
  group('collapseOnBack', () {
    Future<DismissibleSheetController> open(WidgetTester tester) async {
      final sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      final home = await _pumpHome(tester);
      Navigator.of(home).push(
        MaterialPageRoute<void>(
          builder: (_) => Material(
            child: DismissibleSheet(
              sheetController: sheet,
              detents: _all,
              collapseOnBack: true,
              builder: (_, controller) => _list(controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return sheet;
    }

    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    for (final detent in [_half, _full]) {
      testWidgets('makes the sheet small first, from $detent', (tester) async {
        final sheet = await open(tester);
        sheet.animateTo(detent);
        await tester.pumpAndSettle();
        await back(tester);
        expect(sheet.detent, _low);
        expect(_top(tester), _lowTop);
        await back(tester);
        expect(find.byKey(_sheet), findsNothing);
      });
    }

    testWidgets('leaves at once from the smallest detent', (tester) async {
      await open(tester);
      await back(tester);
      expect(find.byKey(_sheet), findsNothing);
    });

    testWidgets('counts from where a drag leaves it', (tester) async {
      final sheet = await open(tester);
      await tester.flingFrom(
        const Offset(400, _lowTop + 20),
        const Offset(0, -80),
        1500,
      );
      await tester.pumpAndSettle();
      expect(sheet.detent, _half);
      await back(tester);
      expect(sheet.detent, _low);
    });

    testWidgets('leaves at once from detents of the same size', (tester) async {
      final sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      const large = DismissibleSheetDetent.pixels(1000);
      const larger = DismissibleSheetDetent.pixels(2000);
      final home = await _pumpHome(tester);
      Navigator.of(home).push(
        MaterialPageRoute<void>(
          builder: (_) => Material(
            child: DismissibleSheet(
              sheetController: sheet,
              detents: const [large, larger],
              collapseOnBack: true,
              builder: (_, controller) => _list(controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final detent in [large, larger]) {
        sheet.animateTo(detent);
        await tester.pumpAndSettle();
        expect(
          ModalRoute.of(tester.element(find.byKey(_sheet)))!.popDisposition,
          RoutePopDisposition.pop,
        );
      }
      await back(tester);
      expect(find.byKey(_sheet), findsNothing);
    });

    testWidgets('can change without a reset of the content', (tester) async {
      final sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      var collapse = false;
      late StateSetter update;
      final home = await _pumpHome(tester);
      Navigator.of(home).push(
        MaterialPageRoute<void>(
          builder: (_) => StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return Material(
                child: DismissibleSheet(
                  sheetController: sheet,
                  detents: _all,
                  initialDetent: _full,
                  collapseOnBack: collapse,
                  builder: (_, controller) => _list(controller),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
      scrollable.position.jumpTo(300);
      for (final value in [true, false, true]) {
        update(() => collapse = value);
        await tester.pumpAndSettle();
        expect(
          tester.state<ScrollableState>(find.byType(Scrollable)),
          same(scrollable),
        );
        expect(scrollable.position.pixels, 300);
        expect(
          ModalRoute.of(tester.element(find.byKey(_sheet)))!.popDisposition,
          value ? RoutePopDisposition.doNotPop : RoutePopDisposition.pop,
        );
      }
      await back(tester);
      expect(sheet.detent, _low);
      sheet.animateTo(_full);
      await tester.pumpAndSettle();
      update(() => collapse = false);
      await tester.pumpAndSettle();
      await back(tester);
      expect(find.byKey(_sheet), findsNothing);
    });
  });

  group('the visible area', () {
    const footer = Key('footer');
    const phone = Size(400, 800);

    Future<DismissibleSheetController> open(
      WidgetTester tester, {
      DismissiblePageSide side = DismissiblePageSide.down,
      bool enableDrag = true,
      List<DismissibleSheetDetent>? detents = const [_low, _half, _full],
    }) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = phone
        ..padding = const FakeViewPadding(bottom: 30);
      addTearDown(tester.view.reset);
      final sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        side: side,
        detents: detents,
        sheetController: sheet,
        enableDrag: enableDrag,
        builder: (_, __) => Material(
          key: _sheet,
          child: DismissibleSheetVisibleArea(
            child: Align(
              alignment: switch (side) {
                DismissiblePageSide.down => Alignment.bottomCenter,
                DismissiblePageSide.up => Alignment.topCenter,
                DismissiblePageSide.start => Alignment.centerLeft,
                DismissiblePageSide.end => Alignment.centerRight,
              },
              child: const SafeArea(
                child: SizedBox.square(key: footer, dimension: 40),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return sheet;
    }

    Rect rect(WidgetTester tester) => tester.getRect(find.byKey(footer));

    for (final enableDrag in [true, false]) {
      testWidgets('keeps a footer on screen, enableDrag: $enableDrag',
          (tester) async {
        final sheet = await open(tester, enableDrag: enableDrag);
        for (final detent in [_low, _half, _full]) {
          sheet.animateTo(detent);
          for (var i = 0; i < 60; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            // A spring can move the sheet a little past fully open.
            expect(rect(tester).bottom, moreOrLessEquals(770, epsilon: 0.5));
          }
          await tester.pumpAndSettle();
        }
      });
    }

    for (final (side, edge) in [
      (DismissiblePageSide.up, (Rect rect) => rect.top),
      (DismissiblePageSide.start, (Rect rect) => rect.left),
      (DismissiblePageSide.end, (Rect rect) => 400 - rect.right),
    ]) {
      testWidgets('of a sheet at ${side.name}', (tester) async {
        final sheet = await open(tester, side: side);
        for (final detent in [_low, _full]) {
          sheet.animateTo(detent);
          await tester.pumpAndSettle();
          expect(edge(rect(tester)), moreOrLessEquals(0));
        }
      });
    }

    testWidgets('is that of the sheet inside a DismissiblePage',
        (tester) async {
      final sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            sheetController: sheet,
            detents: _all,
            builder: (_, __) => Material(
              key: _sheet,
              child: DismissiblePage(
                onDismissed: () {},
                direction: DismissiblePageDismissDirection.startToEnd,
                child: const DismissibleSheetVisibleArea(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox.square(key: footer, dimension: 40),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      for (final detent in _all) {
        sheet.animateTo(detent);
        await tester.pumpAndSettle();
        expect(rect(tester).bottom, moreOrLessEquals(600));
      }
    });

    testWidgets('leaves with the sheet', (tester) async {
      await open(tester);
      final distance = rect(tester).top - _top(tester);
      final drag = await tester.startGesture(rect(tester).center);
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(const Offset(0, 15));
        await tester.pump();
        expect(rect(tester).top - _top(tester), moreOrLessEquals(distance));
      }
      expect(rect(tester).top, greaterThan(800));
      await drag.up();
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
    });

    testWidgets('is all of a sheet without detents, and outside of one',
        (tester) async {
      await open(tester, detents: null);
      expect(rect(tester).bottom, 770);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: DismissibleSheetVisibleArea(child: SizedBox.expand()),
        ),
      );
      expect(tester.getSize(find.byType(SizedBox)), phone);
    });
  });

  group('detents', () {
    late ScrollController list;

    Future<void> open(
      WidgetTester tester, {
      DismissibleSheetDetent? initial,
      DismissibleSheetController? controller,
    }) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: _all,
        initialDetent: initial,
        sheetController: controller,
        semanticLabel: 'Places',
        builder: (_, controller) => _list(list = controller),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('opens at the smallest', (tester) async {
      await open(tester);
      expect(_top(tester), _lowTop);
    });

    testWidgets('opens at the initial one', (tester) async {
      await open(tester, initial: _half);
      expect(_top(tester), _halfTop);
    });

    testWidgets('the transition never shows more than the detent',
        (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: _all,
        builder: (_, controller) => _list(controller),
      );
      await tester.pump();
      var last = 600.0;
      expect(_top(tester), greaterThanOrEqualTo(600));
      await tester.pump(const Duration(milliseconds: 1));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(_top(tester), inInclusiveRange(_lowTop - .01, last + .01));
        last = _top(tester);
      }
      expect(last, _lowTop);
    });

    testWidgets('a pull up opens it fully, then the same pull scrolls',
        (tester) async {
      await open(tester);
      final gesture =
          await _drag(tester, const Offset(400, 590), const Offset(0, -300));
      expect(_top(tester), greaterThan(_fullTop));
      expect(list.offset, 0);
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_top(tester), _fullTop);
      expect(list.offset, greaterThan(50));
      await _release(tester, gesture);
      expect(_top(tester), _fullTop);

      // A scrolled list scrolls back and leaves the sheet alone.
      final back =
          await _drag(tester, const Offset(400, 200), const Offset(0, 300));
      expect(_top(tester), _fullTop);
      await _release(tester, back);
      expect(_top(tester), _fullTop);
      expect(list.offset, 0);
    });

    testWidgets('a slow release goes to the nearest one', (tester) async {
      await open(tester);
      await _release(
        tester,
        await _drag(tester, const Offset(400, 500), const Offset(0, -110)),
      );
      expect(_top(tester), _halfTop);
      await _release(
        tester,
        await _drag(tester, const Offset(400, 500), const Offset(0, -60)),
      );
      expect(_top(tester), _halfTop);
      await _release(
        tester,
        await _drag(tester, const Offset(400, 350), const Offset(0, 110)),
      );
      expect(_top(tester), _lowTop);
    });

    testWidgets('a flick moves by one, and closes from the smallest',
        (tester) async {
      await open(tester);
      Future<void> flick(double by, double from) async {
        await tester.flingFrom(Offset(400, from), Offset(0, by), 1500);
        await tester.pumpAndSettle();
      }

      await flick(-60, 550);
      expect(_top(tester), _halfTop);
      await flick(-60, 550);
      expect(_top(tester), _fullTop);
      expect(list.offset, 0);
      await flick(60, 200);
      expect(_top(tester), _halfTop);
      await flick(60, 350);
      expect(_top(tester), _lowTop);
      await flick(60, 450);
      expect(find.byKey(_sheet), findsNothing);
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('a long slow pull from fully open closes only past the lowest',
        (tester) async {
      await open(tester, initial: _full);
      final alpha = _barrierAlpha(tester);
      var gesture =
          await _drag(tester, const Offset(400, 100), const Offset(0, 330));
      expect(_barrierAlpha(tester), alpha);
      await _release(tester, gesture);
      expect(_top(tester), _lowTop);

      gesture =
          await _drag(tester, const Offset(400, 420), const Offset(0, 130));
      expect(_barrierAlpha(tester), lessThan(alpha));
      await _release(tester, gesture);
      expect(find.byKey(_sheet), findsNothing);
    });

    testWidgets('a refused swipe comes back to the smallest', (tester) async {
      final home = await _pumpHome(tester);
      var refused = 0;
      home.showDismissibleSheet<void>(
        detents: _all,
        builder: (_, controller) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (_, __) => refused++,
          child: _list(controller),
        ),
      );
      await tester.pumpAndSettle();
      await _release(
        tester,
        await _drag(tester, const Offset(400, 420), const Offset(0, 150)),
      );
      expect(refused, 1);
      expect(_top(tester), _lowTop);
    });

    testWidgets('keeps its detent when the screen changes', (tester) async {
      addTearDown(tester.view.reset);
      await open(tester, initial: _half);
      tester.view.physicalSize = const Size(2400, 2400);
      await tester.pumpAndSettle();
      expect(_top(tester), 400);
    });

    testWidgets('a detent larger than the space is limited', (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: const [DismissibleSheetDetent.pixels(5000)],
        builder: (_, controller) => _list(controller),
      );
      await tester.pumpAndSettle();
      expect(_top(tester), 0);
    });

    testWidgets('screen readers step through them', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      SemanticsNode node() => tester.semantics.find(
            find
                .ancestor(
                  of: find.byKey(_sheet),
                  matching: find.byWidgetPredicate(
                    (widget) =>
                        widget is Semantics &&
                        widget.properties.onIncrease != null,
                  ),
                )
                .first,
          );
      void act(SemanticsAction action) =>
          node().owner!.performAction(node().id, action);
      Rect rect() {
        final box = tester.renderObject<RenderBox>(find.byKey(_sheet));
        final visible = node();
        var transform = visible.transform ?? Matrix4.identity();
        for (var parent = visible.parent;
            parent != null;
            parent = parent.parent) {
          transform =
              (parent.transform ?? Matrix4.identity()) * transform as Matrix4;
        }
        expect(box.hasSize, isTrue);
        final global = MatrixUtils.transformRect(transform, visible.rect);
        final ratio = tester.view.devicePixelRatio;
        return global.topLeft / ratio & global.size / ratio;
      }

      // It covers the visible part only, or it would hide the page's buttons.
      expect(rect().top, moreOrLessEquals(_lowTop));
      act(SemanticsAction.increase);
      await tester.pumpAndSettle();
      expect(_top(tester), _halfTop);
      act(SemanticsAction.decrease);
      await tester.pumpAndSettle();
      expect(_top(tester), _lowTop);
      act(SemanticsAction.dismiss);
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
      handle.dispose();
    });

    testWidgets('screen readers skip detents limited to the same size',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            semanticLabel: 'Places',
            detents: const [
              _low,
              DismissibleSheetDetent.pixels(5000),
              DismissibleSheetDetent.fraction(1),
            ],
            builder: (_, __) =>
                const Material(key: _sheet, child: SizedBox.expand()),
          ),
        ),
      );
      Future<void> act(SemanticsAction action) async {
        final node = find.semantics.byLabel('Places').evaluate().single;
        node.owner!.performAction(node.id, action);
        await tester.pumpAndSettle();
      }

      await act(SemanticsAction.increase);
      expect(_top(tester), 0);
      await act(SemanticsAction.increase);
      expect(_top(tester), 0);
      await act(SemanticsAction.decrease);
      expect(_top(tester), _lowTop);
      handle.dispose();
    });

    testWidgets('a stretch lays its content out once per frame',
        (tester) async {
      final heights = <double>[];
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            detents: const [_half],
            builder: (_, __) => Material(
              key: _sheet,
              child: LayoutBuilder(
                builder: (_, constraints) {
                  heights.add(constraints.maxHeight);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );
      final gesture =
          await _drag(tester, const Offset(400, 400), const Offset(0, -60));
      for (var i = 0; i < 5; i++) {
        heights.clear();
        await gesture.moveBy(const Offset(0, -5));
        await tester.pump(const Duration(milliseconds: 16));
        expect(heights, hasLength(1));
        expect(heights.single, greaterThan(300));
      }
      await _release(tester, gesture);
      expect(_rect(tester), const Rect.fromLTRB(80, 300, 720, 600));
    });

    testWidgets('opens fully for the keyboard and goes back', (tester) async {
      addTearDown(tester.view.reset);
      final home = await _pumpHome(tester);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      home.showDismissibleSheet<void>(
        detents: _all,
        builder: (_, __) => Material(
          key: _sheet,
          child: Align(
            alignment: Alignment.topCenter,
            child: TextField(focusNode: focus),
          ),
        ),
      );
      await tester.pumpAndSettle();
      focus.requestFocus();
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pumpAndSettle();
      expect(_rect(tester).bottom, 400);
      expect(_top(tester), 0);
      tester.view.viewInsets = FakeViewPadding.zero;
      focus.unfocus();
      await tester.pumpAndSettle();
      expect(_top(tester), _lowTop);
    });

    testWidgets('the expansion goes from the smallest detent to the largest',
        (tester) async {
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      expect(controller.expansion, 0);
      await open(tester, controller: controller);
      expect(controller.expansion, 0);

      // The detents are at 200, 300 and 540.
      controller.animateTo(_half);
      await tester.pumpAndSettle();
      expect(controller.expansion, moreOrLessEquals(100 / 340));
      controller.animateTo(_full);
      await tester.pumpAndSettle();
      expect(controller.expansion, 1);

      controller.animateTo(_low);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(const Offset(400, 420));
      await gesture.moveBy(const Offset(0, 20));
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      expect(controller.extent, lessThan(200));
      expect(controller.expansion, 0);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a controller moves, follows and closes the sheet',
        (tester) async {
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      final extents = <double>[];
      controller.addListener(() => extents.add(controller.extent));
      expect(controller.isAttached, isFalse);
      expect(controller.detent, isNull);

      await open(tester, controller: controller);
      expect(controller.isAttached, isTrue);
      expect(controller.detent, _low);
      expect(controller.extent, 200);

      extents.clear();
      controller.animateTo(_full);
      expect(controller.detent, _full);
      await tester.pumpAndSettle();
      expect(_top(tester), _fullTop);
      expect(controller.extent, 540);
      expect(extents.length, greaterThan(2));
      expect(extents.any((extent) => extent > 210 && extent < 530), isTrue);

      controller.dismiss();
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
      expect(controller.isAttached, isFalse);
    });

    testWidgets('a controller takes the sheet from the finger', (tester) async {
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      await open(tester, controller: controller);
      final gesture =
          await _drag(tester, const Offset(400, 420), const Offset(0, 120));
      controller.animateTo(_half);
      await tester.pumpAndSettle();
      await _release(tester, gesture);
      expect(_top(tester), _halfTop);
    });
  });

  group('a controller keeps the sheet from a finger that goes on', () {
    Future<void> check(
      WidgetTester tester,
      Widget Function(ScrollController controller) content,
    ) async {
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            detents: _all,
            sheetController: controller,
            builder: (_, list) => content(list),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final (detent, top) in [(_half, _halfTop), (_full, _fullTop)]) {
        controller.animateTo(_low);
        // A list without the sheet's controller only moves it from its top.
        for (final list
            in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
          list.position.jumpTo(0);
        }
        await tester.pumpAndSettle();
        final gesture =
            await _drag(tester, const Offset(400, 580), const Offset(0, -60));
        expect(_top(tester), lessThan(_lowTop));
        controller.animateTo(detent);
        for (final step in [-3.0, 3.0]) {
          for (var i = 0; i < 40; i++) {
            await gesture.moveBy(Offset(0, step));
            await tester.pump(const Duration(milliseconds: 16));
          }
        }
        expect(_top(tester), moreOrLessEquals(top));
        await _release(tester, gesture);
        expect(_top(tester), moreOrLessEquals(top));
      }
      // Another touch moves it again, from the top of the list.
      for (final list
          in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
        list.position.jumpTo(0);
      }
      await tester.pumpAndSettle();
      final gesture =
          await _drag(tester, const Offset(400, 100), const Offset(0, 100));
      expect(_top(tester), greaterThan(_fullTop + 40));
      await _release(tester, gesture);
    }

    testWidgets('on its content', (tester) async {
      await check(
        tester,
        (_) => const Material(key: _sheet, child: SizedBox.expand()),
      );
    });

    testWidgets('on its list', (tester) => check(tester, _list));
  });

  group('persistent', () {
    for (final side in DismissiblePageSide.values) {
      testWidgets('${side.name} does not paint beside its space',
          (tester) async {
        const boundary = Key('boundary');
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: boundary,
              child: ColoredBox(
                color: const Color(0xff0000ff),
                child: Padding(
                  padding: const EdgeInsets.all(150),
                  child: DismissibleSheet(
                    side: side,
                    style: const DismissibleSheetStyle(
                      borderRadius: BorderRadius.zero,
                    ),
                    detents: const [
                      DismissibleSheetDetent.pixels(50),
                      DismissibleSheetDetent.fraction(1),
                    ],
                    builder: (_, __) =>
                        const ColoredBox(color: Color(0xffff0000)),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final image = await tester.runAsync(
          () => tester
              .renderObject<RenderRepaintBoundary>(find.byKey(boundary))
              .toImage(),
        );
        final bytes = (await tester.runAsync(image!.toByteData))!;
        bool isSheet(int x, int y) =>
            bytes.getUint8((y * image.width + x) * 4) > 128;
        // Inside and outside of the edge where the sheet is.
        final (inside, outside) = switch (side) {
          DismissiblePageSide.down => ((400, 440), (400, 460)),
          DismissiblePageSide.up => ((400, 160), (400, 140)),
          DismissiblePageSide.start => ((160, 300), (140, 300)),
          DismissiblePageSide.end => ((640, 300), (660, 300)),
        };
        expect(isSheet(inside.$1, inside.$2), isTrue);
        expect(isSheet(outside.$1, outside.$2), isFalse);
        image.dispose();
      });
    }

    Future<({List<int> taps, List<double> dismissed})> pump(
      WidgetTester tester, {
      bool canDismiss = false,
      DismissiblePageSide side = DismissiblePageSide.down,
      TextDirection direction = TextDirection.ltr,
      List<DismissibleSheetDetent>? detents = _all,
    }) async {
      final taps = <int>[];
      final dismissed = <double>[];
      var shown = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: direction,
            child: StatefulBuilder(
              builder: (_, setState) => Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => taps.add(1),
                    ),
                  ),
                  if (shown)
                    DismissibleSheet(
                      side: side,
                      detents: detents,
                      onDismissed: canDismiss
                          ? () => setState(() {
                                dismissed.add(_top(tester));
                                shown = false;
                              })
                          : null,
                      builder: (_, controller) => _list(controller),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (taps: taps, dismissed: dismissed);
    }

    testWidgets('rests at the smallest and leaves the rest usable',
        (tester) async {
      final log = await pump(tester);
      expect(_top(tester), _lowTop);
      await tester.tapAt(const Offset(400, 300));
      expect(log.taps, hasLength(1));
      await tester.tapAt(const Offset(400, 500));
      expect(log.taps, hasLength(1));
      await tester.flingFrom(
        const Offset(400, 550),
        const Offset(0, -60),
        1500,
      );
      await tester.pumpAndSettle();
      expect(_top(tester), _halfTop);
    });

    testWidgets('resists below the smallest and comes back', (tester) async {
      await pump(tester);
      final gesture =
          await _drag(tester, const Offset(400, 420), const Offset(0, 170));
      expect(_top(tester), inExclusiveRange(_lowTop + 20, _lowTop + 90));
      await _release(tester, gesture);
      expect(_top(tester), _lowTop);
      await tester.flingFrom(
        const Offset(400, 450),
        const Offset(0, 100),
        3000,
      );
      await tester.pumpAndSettle();
      expect(_top(tester), _lowTop);
    });

    testWidgets('reports a dismissal once, off-screen', (tester) async {
      final log = await pump(tester, canDismiss: true);
      await tester.flingFrom(const Offset(400, 450), const Offset(0, 60), 1500);
      await tester.pumpAndSettle();
      expect(log.dismissed, hasLength(1));
      expect(log.dismissed.single, greaterThanOrEqualTo(595));
      expect(find.byKey(_sheet), findsNothing);
    });

    for (final (side, direction, rest, toward) in [
      (
        DismissiblePageSide.up,
        TextDirection.ltr,
        (0.0, 200.0),
        const Offset(0, -1)
      ),
      (
        DismissiblePageSide.start,
        TextDirection.ltr,
        (0.0, 200.0),
        const Offset(-1, 0)
      ),
      (
        DismissiblePageSide.end,
        TextDirection.ltr,
        (600.0, 800.0),
        const Offset(1, 0)
      ),
      (
        DismissiblePageSide.start,
        TextDirection.rtl,
        (600.0, 800.0),
        const Offset(1, 0)
      ),
      (
        DismissiblePageSide.end,
        TextDirection.rtl,
        (0.0, 200.0),
        const Offset(-1, 0)
      ),
    ]) {
      testWidgets('${side.name} in ${direction.name} opens, and leaves to it',
          (tester) async {
        final log = await pump(
          tester,
          side: side,
          direction: direction,
          canDismiss: true,
        );
        final screen = Offset.zero & const Size(800, 600);
        final isVertical = toward.dx == 0;
        void expectVisible(double extent) {
          final visible = _rect(tester).intersect(screen);
          expect(isVertical ? visible.height : visible.width, extent);
          expect(
            isVertical
                ? visible.top
                : (toward.dx < 0 ? visible.left : visible.right),
            toward.dx > 0 ? 800 : 0,
          );
        }

        expectVisible(200);
        expect(rest.$2 - rest.$1, 200);
        final inside = isVertical
            ? const Offset(400, 100)
            : Offset((rest.$1 + rest.$2) / 2, 300);
        await tester.flingFrom(inside, toward * -60, 1500);
        await tester.pumpAndSettle();
        expectVisible(isVertical ? 300 : 400);
        if (isVertical) {
          // A pull up scrolls the list of a top sheet until it is at its end.
          final list =
              tester.state<ScrollableState>(find.byType(Scrollable)).position;
          list.jumpTo(list.maxScrollExtent);
          await tester.pump();
        }
        await tester.flingFrom(inside, toward * 60, 1500);
        await tester.pumpAndSettle();
        expectVisible(200);
        await tester.flingFrom(inside, toward * 60, 1500);
        await tester.pumpAndSettle();
        expect(log.dismissed, hasLength(1));
      });
    }

    testWidgets('can turn dismissible while open', (tester) async {
      Widget app({required bool canDismiss}) => MaterialApp(
            home: DismissibleSheet(
              onDismissed: canDismiss ? () {} : null,
              builder: (_, __) =>
                  const Material(key: _sheet, child: SizedBox(height: 200)),
            ),
          );
      await tester.pumpWidget(app(canDismiss: false));
      await _release(
        tester,
        await _drag(tester, const Offset(400, 420), const Offset(0, 150)),
      );
      expect(_top(tester), _lowTop);
      await tester.pumpWidget(app(canDismiss: true));
      await _release(
        tester,
        await _drag(tester, const Offset(400, 420), const Offset(0, 150)),
      );
      expect(_top(tester), greaterThanOrEqualTo(595));
    });
  });

  group('modal sides', () {
    for (final (side, size, by) in [
      (
        DismissiblePageSide.up,
        const Rect.fromLTRB(80, 0, 720, 200),
        const Offset(0, -120)
      ),
      (
        DismissiblePageSide.end,
        const Rect.fromLTRB(500, 0, 800, 600),
        const Offset(150, 0)
      ),
      (
        DismissiblePageSide.start,
        const Rect.fromLTRB(0, 0, 300, 600),
        const Offset(-150, 0)
      ),
    ]) {
      testWidgets('${side.name} sizes to its content and is dragged away',
          (tester) async {
        final home = await _pumpHome(tester);
        home.showDismissibleSheet<void>(
          side: side,
          builder: (_, __) => const Material(
            key: _sheet,
            child: SizedBox(width: 300, height: 200),
          ),
        );
        await tester.pumpAndSettle();
        expect(_rect(tester), size);
        await _release(tester, await _drag(tester, size.center, by));
        expect(find.byKey(_sheet), findsNothing);
      });
    }
  });

  group('stretch', () {
    for (final stretch in [true, false]) {
      testWidgets('${stretch ? 'follows' : 'ignores'} a pull past fully open',
          (tester) async {
        final home = await _pumpHome(tester);
        home.showDismissibleSheet<void>(
          style: DismissibleSheetStyle(
            enableStretch: stretch,
          ),
          builder: (_, __) => const Material(
            key: _sheet,
            child: SizedBox(height: 200),
          ),
        );
        await tester.pumpAndSettle();
        final gesture =
            await _drag(tester, const Offset(400, 500), const Offset(0, -200));
        final rect = _rect(tester);
        // Larger, and no gap below it.
        expect(rect.bottom, moreOrLessEquals(600));
        expect(
          rect.top,
          stretch ? inExclusiveRange(_lowTop - 90, _lowTop - 20) : _lowTop,
        );
        await _release(tester, gesture);
        expect(_rect(tester), const Rect.fromLTRB(80, 400, 720, 600));
      });
    }

    testWidgets('a list scrolls instead', (tester) async {
      final home = await _pumpHome(tester);
      late ScrollController list;
      home.showDismissibleSheet<void>(
        builder: (_, controller) => _list(list = controller),
      );
      await tester.pumpAndSettle();
      final gesture =
          await _drag(tester, const Offset(400, 500), const Offset(0, -200));
      expect(_top(tester), _fullTop);
      expect(list.offset, greaterThan(100));
      await _release(tester, gesture);
    });
  });

  group('scaleBackground', () {
    for (final heroes in [false, true]) {
      testWidgets('follows the sheet${heroes ? ' with heroes' : ''}',
          (tester) async {
        final home = await _pumpHome(tester);
        final controller = DismissibleSheetController();
        addTearDown(controller.dispose);
        double left() => tester.getRect(find.byType(Scaffold)).left;
        home.showDismissibleSheet<void>(
          style: const DismissibleSheetStyle(
            scaleBackground: true,
          ),
          enableHeroes: heroes,
          detents: const [_low, _full],
          sheetController: controller,
          builder: (_, controller) => _list(controller),
        );
        await tester.pumpAndSettle();
        expect(left(), 0);
        controller.animateTo(_full);
        await tester.pumpAndSettle();
        expect(left(), moreOrLessEquals(32));
        final gesture =
            await _drag(tester, const Offset(400, 100), const Offset(0, 150));
        expect(left(), inExclusiveRange(1, 31));
        await _release(tester, gesture);
        controller.animateTo(_full);
        await tester.pumpAndSettle();
        Navigator.of(home).pop();
        await tester.pumpAndSettle();
        expect(left(), 0);
        // The page is usable, also after it is built again.
        expect(find.byKey(_sheet), findsNothing);
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: Text('Again'))),
        );
        await tester.pumpAndSettle();
        expect(find.text('Again'), findsOneWidget);
        expect(left(), 0);
      });
    }

    for (final initial in [null, _low]) {
      testWidgets('does not flash without a transition, from $initial',
          (tester) async {
        final home = await _pumpHome(tester);
        home.showDismissibleSheet<void>(
          style: const DismissibleSheetStyle(scaleBackground: true),
          detents: const [_low, _full],
          initialDetent: initial,
          transitionDuration: Duration.zero,
          builder: (_, controller) => _list(controller),
        );
        for (var i = 0; i < 3; i++) {
          await tester.pump();
          expect(tester.getRect(find.byType(Scaffold)).left, 0);
        }
        expect(find.byKey(_sheet), findsOneWidget);
      });
    }

    testWidgets('is off by default', (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        builder: (_, controller) => _list(controller),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(Scaffold)),
        const Rect.fromLTRB(0, 0, 800, 600),
      );
    });
  });

  group('edge cases', () {
    Widget sheetList(
      ScrollController? controller, {
      ScrollPhysics? physics,
      int count = 50,
    }) =>
        Material(
          key: _sheet,
          child: ListView.builder(
            controller: controller,
            physics: physics,
            itemExtent: 50,
            itemCount: count,
            itemBuilder: (_, index) => Text('Item $index'),
          ),
        );

    for (final physics in <ScrollPhysics>[
      const BouncingScrollPhysics(),
      const ClampingScrollPhysics(),
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
    ]) {
      for (final count in [2, 50]) {
        testWidgets(
            '$count items with ${physics.runtimeType} '
            '(${physics.parent.runtimeType}) expand, collapse and close',
            (tester) async {
          final home = await _pumpHome(tester);
          home.showDismissibleSheet<void>(
            detents: const [_low, _full],
            builder: (_, controller) =>
                sheetList(controller, physics: physics, count: count),
          );
          await tester.pumpAndSettle();
          await _release(
            tester,
            await _drag(tester, const Offset(400, 450), const Offset(0, -250)),
          );
          expect(_top(tester), _fullTop);
          await _release(
            tester,
            await _drag(tester, const Offset(400, 110), const Offset(0, 250)),
          );
          expect(_top(tester), _lowTop);
          await _release(
            tester,
            await _drag(tester, const Offset(400, 420), const Offset(0, 150)),
          );
          expect(find.byKey(_sheet), findsNothing);
        });
      }
    }

    testWidgets('a second finger keeps the sheet when the first one lifts',
        (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: _all,
        builder: (_, controller) => sheetList(controller),
      );
      await tester.pumpAndSettle();
      final first =
          await _drag(tester, const Offset(300, 500), const Offset(0, -80));
      final second = await tester.startGesture(const Offset(500, 500));
      for (var i = 0; i < 5; i++) {
        await second.moveBy(const Offset(0, -8));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await first.up();
      await tester.pump();
      final before = _top(tester);
      for (var i = 0; i < 5; i++) {
        await second.moveBy(const Offset(0, -8));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_top(tester), lessThan(before));
      await _release(tester, second);
      expect([_lowTop, _halfTop, _fullTop], contains(_top(tester)));
    });

    testWidgets('grabbing it while it settles does not jump', (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: _all,
        builder: (_, controller) => sheetList(controller),
      );
      await tester.pumpAndSettle();
      await tester.flingFrom(
        const Offset(400, 550),
        const Offset(0, -60),
        1500,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final before = _top(tester);
      expect(before, inExclusiveRange(_halfTop, _lowTop));
      final gesture = await tester.startGesture(const Offset(400, 550));
      await gesture.moveBy(const Offset(0, 25));
      await gesture.moveBy(const Offset(0, 5));
      await tester.pump();
      expect((_top(tester) - before).abs(), lessThan(40));
      await _release(tester, gesture);
      expect([_lowTop, _halfTop], contains(_top(tester)));
    });

    testWidgets('a persistent one works with the keyboard in a Scaffold',
        (tester) async {
      addTearDown(tester.view.reset);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                ListView(children: const [SizedBox(height: 3000)]),
                DismissibleSheet(
                  detents: const [_low, _full],
                  builder: (_, __) => Material(
                    key: _sheet,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: TextField(focusNode: focus),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The list behind it scrolls, and the sheet stays.
      await tester.dragFrom(const Offset(400, 300), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        greaterThan(100),
      );
      expect(_top(tester), _lowTop);

      focus.requestFocus();
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pumpAndSettle();
      expect(_rect(tester).bottom, 400);
      expect(_top(tester), moreOrLessEquals(40));
      focus.unfocus();
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(_top(tester), _lowTop);
    });

    testWidgets('detents can change while it is open', (tester) async {
      Widget app(List<DismissibleSheetDetent>? detents) => MaterialApp(
            home: DismissibleSheet(
              detents: detents,
              builder: (_, controller) => sheetList(controller),
            ),
          );
      await tester.pumpWidget(app(_all));
      expect(_top(tester), _lowTop);
      await tester.pumpWidget(app(const [_low, _half]));
      await tester.pumpAndSettle();
      expect(_top(tester), _lowTop);
      await tester.pumpWidget(app(const [_half]));
      await tester.pumpAndSettle();
      expect(_top(tester), _halfTop);
      await tester.pumpWidget(app(null));
      await tester.pumpAndSettle();
      expect(_top(tester), _fullTop);
    });

    testWidgets('two sheets with a scaled background close one by one',
        (tester) async {
      final home = await _pumpHome(tester);
      const other = Key('other');
      home.showDismissibleSheet<void>(
        style: const DismissibleSheetStyle(
          scaleBackground: true,
        ),
        builder: (_, controller) => sheetList(controller),
      );
      await tester.pumpAndSettle();
      home.showDismissibleSheet<void>(
        style: const DismissibleSheetStyle(
          scaleBackground: true,
        ),
        builder: (_, __) =>
            const Material(key: other, child: SizedBox(height: 200)),
      );
      await tester.pumpAndSettle();
      expect(_rect(tester).width, lessThan(640));
      // The page and the barrier below the first sheet stay visible.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is ColoredBox && widget.color == const Color(0xff000000),
        ),
        findsOneWidget,
      );
      await _release(
        tester,
        await _drag(tester, const Offset(400, 450), const Offset(0, 140)),
      );
      expect(find.byKey(other), findsNothing);
      expect(_rect(tester), const Rect.fromLTRB(80, 60, 720, 600));
      await _release(
        tester,
        await _drag(tester, const Offset(400, 100), const Offset(0, 300)),
      );
      expect(find.byKey(_sheet), findsNothing);
      expect(tester.getRect(find.byType(Scaffold)).left, 0);
    });

    testWidgets('initialDetent has to be one of the detents', (tester) async {
      final home = await _pumpHome(tester);
      expect(
        () => home.showDismissibleSheet<void>(
          detents: const [_low],
          initialDetent: _full,
          builder: (_, __) => const SizedBox(),
        ),
        throwsAssertionError,
      );
    });
  });

  group('regressions', () {
    // The sheet moves from 400 to 200 px high on a screen of 600.
    for (final (name, detents, rest) in [
      ('a larger one', const [_low, DismissibleSheetDetent.pixels(550)], 400.0),
      (
        'a smaller one',
        const [_low, DismissibleSheetDetent.pixels(350)],
        400.0
      ),
      // It is larger than this when the detents change.
      ('only one', const [DismissibleSheetDetent.pixels(250)], 350.0),
    ]) {
      testWidgets(
          'changing the largest detent to $name does not make a moving '
          'sheet jump', (tester) async {
        final sheet = DismissibleSheetController();
        addTearDown(sheet.dispose);
        const start = DismissibleSheetDetent.pixels(400);
        var current = const [_low, start];
        late StateSetter update;
        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return DismissibleSheet(
                  sheetController: sheet,
                  detents: current,
                  builder: (_, controller) => _list(controller),
                );
              },
            ),
          ),
        );
        sheet.animateTo(start);
        await tester.pumpAndSettle();
        expect(_top(tester), 200);
        sheet.animateTo(_low);
        await tester.pump();
        while (_top(tester) < 270) {
          await tester.pump(const Duration(milliseconds: 8));
        }
        var last = _top(tester);
        final isTooLarge = detents.length == 1;
        update(() => current = detents);
        for (var i = 0; i < 150; i++) {
          await tester.pump(const Duration(milliseconds: 8));
          final top = _top(tester);
          if (isTooLarge) {
            // It can't be larger than its only detent, and stays there.
            expect(top, moreOrLessEquals(rest));
          } else {
            expect(top, inInclusiveRange(last - 2, last + 25));
          }
          last = top;
        }
        await tester.pumpAndSettle();
        expect(_top(tester), rest);
      });
    }

    Widget fixed(double height) =>
        Material(key: _sheet, child: SizedBox(height: height));

    for (final (side, center, toward) in [
      (DismissiblePageSide.up, const Offset(400, 100), const Offset(0, -1)),
      (DismissiblePageSide.end, const Offset(700, 300), const Offset(1, 0)),
      (DismissiblePageSide.start, const Offset(100, 300), const Offset(-1, 0)),
    ]) {
      testWidgets('${side.name} needs as long a pull as a bottom sheet',
          (tester) async {
        final home = await _pumpHome(tester);
        home.showDismissibleSheet<void>(
          side: side,
          builder: (_, __) => const Material(
            key: _sheet,
            child: SizedBox(width: 200, height: 200),
          ),
        );
        await tester.pumpAndSettle();
        await _release(tester, await _drag(tester, center, toward * 60));
        expect(find.byKey(_sheet), findsOneWidget);
        await _release(tester, await _drag(tester, center, toward * 90));
        expect(find.byKey(_sheet), findsNothing);
      });
    }

    testWidgets('it opens fully while the keyboard is still moving',
        (tester) async {
      addTearDown(tester.view.reset);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: const [_low, _full],
        sheetController: controller,
        builder: (_, __) => Material(
          key: _sheet,
          child: Align(
            alignment: Alignment.topCenter,
            child: TextField(focusNode: focus),
          ),
        ),
      );
      await tester.pumpAndSettle();
      focus.requestFocus();
      // 40 frames, 5 logical pixels each.
      for (var i = 1; i <= 40; i++) {
        tester.view.viewInsets = FakeViewPadding(bottom: 210 + i * 15);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(controller.extent, moreOrLessEquals(330, epsilon: 5));
    });

    testWidgets('a controller hears that the content got larger',
        (tester) async {
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      var heard = 0.0;
      controller.addListener(() => heard = controller.extent);
      Widget app(double height) => MaterialApp(
            home: DismissibleSheet(
              sheetController: controller,
              builder: (_, __) => fixed(height),
            ),
          );
      await tester.pumpWidget(app(200));
      expect(heard, 200);
      await tester.pumpWidget(app(300));
      expect(heard, 300);
    });

    for (final swipe in [false, true]) {
      testWidgets('a short one leaves by its own size, swiped: $swipe',
          (tester) async {
        final controller = DismissibleSheetController();
        addTearDown(controller.dispose);
        var dismissed = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: DismissibleSheet(
              sheetController: controller,
              onDismissed: () => dismissed++,
              builder: (_, __) => fixed(200),
            ),
          ),
        );
        if (swipe) {
          final gesture = await _drag(
            tester,
            const Offset(400, 450),
            const Offset(0, 140),
          );
          await gesture.up();
        } else {
          controller.dismiss();
        }
        var last = 0.0;
        for (var i = 0; i < 60 && dismissed == 0; i++) {
          await tester.pump(const Duration(milliseconds: 8));
          last = _top(tester);
          expect(last, lessThanOrEqualTo(600));
        }
        expect(last, 600);
        await tester.pumpAndSettle();
        expect(dismissed, 1);
      });
    }

    testWidgets('one dragged past the edge does not come back', (tester) async {
      var dismissed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            onDismissed: () => dismissed++,
            builder: (_, __) => fixed(100),
          ),
        ),
      );
      final gesture =
          await _drag(tester, const Offset(400, 510), const Offset(0, 150));
      final top = _top(tester);
      expect(top, greaterThan(600));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 16));
      expect(_top(tester), top);
      await tester.pumpAndSettle();
      expect(dismissed, 1);
    });

    testWidgets('it is reported when dragged off-screen to the pixel',
        (tester) async {
      var dismissed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            detents: const [_low],
            onDismissed: () => dismissed++,
            builder: (_, __) => fixed(200),
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(400, 390 + 20));
      for (var i = 0; i < 400 && _top(tester) < 600; i++) {
        await gesture.moveBy(const Offset(0, 1));
        await tester.pump(const Duration(milliseconds: 1));
      }
      expect(_top(tester), 600);
      await _release(tester, gesture);
      expect(dismissed, 1);
    });

    testWidgets('the keyboard can close after the detent is gone',
        (tester) async {
      addTearDown(tester.view.reset);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      Widget app(List<DismissibleSheetDetent> detents) => MaterialApp(
            home: DismissibleSheet(
              detents: detents,
              builder: (_, __) => Material(
                key: _sheet,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: TextField(focusNode: focus),
                ),
              ),
            ),
          );
      await tester.pumpWidget(app(const [_low, _full]));
      focus.requestFocus();
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      await tester.pumpAndSettle();
      await tester.pumpWidget(app(const [_half, _full]));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_top(tester), _fullTop);
    });

    testWidgets('the controller can go before the sheet', (tester) async {
      final controller = DismissibleSheetController();
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: _all,
        sheetController: controller,
        builder: (_, controller) => _list(controller),
      );
      await tester.pumpAndSettle();
      controller.animateTo(_full);
      await tester.pump(const Duration(milliseconds: 16));
      controller.dispose();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_top(tester), _fullTop);
    });

    testWidgets('it goes to the closest size when its detent is removed',
        (tester) async {
      Widget app(List<DismissibleSheetDetent> detents) => MaterialApp(
            home: DismissibleSheet(
              detents: detents,
              builder: (_, controller) => _list(controller),
            ),
          );
      await tester.pumpWidget(app(const [_half, _full]));
      expect(_top(tester), _halfTop);
      await tester.pumpWidget(
        app(const [
          DismissibleSheetDetent.pixels(280),
          DismissibleSheetDetent.pixels(100),
        ]),
      );
      await tester.pumpAndSettle();
      expect(_top(tester), 320);
    });
  });
}
