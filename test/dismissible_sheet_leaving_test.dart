import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _full = DismissibleSheetDetent.fraction(0.9);
const _frame = Duration(milliseconds: 16);

final Finder _finder = find.byKey(_sheet);

// The test screen is 800 x 600.
double _visible(WidgetTester tester) => 600 - tester.getTopLeft(_finder).dy;

Future<BuildContext> _pumpHome(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Text('Home'))),
  );
  return tester.element(find.text('Home'));
}

Future<void> _sendBack(WidgetTester tester, String method, [Object? event]) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/backgesture',
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, event)),
      (_) {},
    );

class _LayoutCounter extends SingleChildRenderObjectWidget {
  const _LayoutCounter({required this.onLayout, super.child});

  final VoidCallback onLayout;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLayoutCounter(onLayout);
}

class _RenderLayoutCounter extends RenderProxyBox {
  _RenderLayoutCounter(this.onLayout);

  final VoidCallback onLayout;

  @override
  void performLayout() {
    onLayout();
    super.performLayout();
  }
}

void main() {
  group('a leaving sheet does not jump', () {
    for (final (from, to) in [(300.0, 540.0), (300.0, 200.0)]) {
      for (final changeAt in [2, 10]) {
        testWidgets(
            'when its content goes from $from to $to in frame $changeAt',
            (tester) async {
          final home = await _pumpHome(tester);
          final controller = DismissibleSheetController();
          addTearDown(controller.dispose);
          final height = ValueNotifier<double>(from);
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
          await tester.pump();

          var last = _visible(tester);
          for (var i = 0; i < 60 && _finder.evaluate().isNotEmpty; i++) {
            final visible = _visible(tester);
            expect(visible, lessThanOrEqualTo(last + 0.01), reason: 'frame $i');
            expect(last - visible, lessThan(60), reason: 'frame $i');
            last = visible;
            if (i == changeAt) height.value = to;
            await tester.pump(_frame);
          }
          expect(_finder, findsNothing);
          expect(last, lessThan(1));
        });
      }
    }
  });

  group('the route goes as soon as the sheet is off-screen', () {
    for (final how in ['dismiss', 'fling', 'slow release']) {
      testWidgets('after a $how', (tester) async {
        final home = await _pumpHome(tester);
        final controller = DismissibleSheetController();
        addTearDown(controller.dispose);
        home.showDismissibleSheet<void>(
          sheetController: controller,
          builder: (_, __) =>
              const Material(key: _sheet, child: SizedBox(height: 300)),
        );
        await tester.pumpAndSettle();
        switch (how) {
          case 'dismiss':
            controller.dismiss();
          case 'fling':
            await tester.flingFrom(
              const Offset(400, 350),
              const Offset(0, 100),
              2000,
            );
          default:
            final gesture = await tester.startGesture(const Offset(400, 350));
            for (var i = 0; i < 20; i++) {
              await gesture.moveBy(const Offset(0, 10));
              await tester.pump(_frame);
            }
            await tester.pump(const Duration(seconds: 1));
            await gesture.up();
        }
        await tester.pump();

        var last = double.infinity;
        var offScreen = 0;
        while (_finder.evaluate().isNotEmpty) {
          last = _visible(tester);
          if (last <= 0) offScreen++;
          await tester.pump(const Duration(milliseconds: 5));
        }
        expect(last, lessThan(1));
        expect(offScreen, lessThanOrEqualTo(3));
      });
    }
  });

  for (final distance in [60.0, 150.0, 250.0]) {
    testWidgets('a pop during a drag of $distance does not bring the sheet up',
        (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        builder: (_, __) =>
            const Material(key: _sheet, child: SizedBox(height: 300)),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(const Offset(400, 320));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(Offset(0, distance / 10));
        await tester.pump(_frame);
      }
      var last = _visible(tester);
      expect(last, lessThan(300));

      Navigator.of(home).pop();
      await tester.pump();
      for (var i = 0; i < 60 && _finder.evaluate().isNotEmpty; i++) {
        expect(_visible(tester), lessThanOrEqualTo(last + 0.01));
        last = _visible(tester);
        await tester.pump(_frame);
      }
      expect(_finder, findsNothing);
      await gesture.up();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a sheet released off-screen goes at once', (tester) async {
    final home = await _pumpHome(tester);
    var isClosed = false;
    home
        .showDismissibleSheet<void>(
          builder: (_, __) =>
              const Material(key: _sheet, child: SizedBox(height: 150)),
        )
        .then((_) => isClosed = true);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(400, 460));
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(0, 10));
      await tester.pump(_frame);
    }
    expect(_visible(tester), lessThan(0));

    await gesture.up();
    await tester.pump();
    await tester.pump();
    expect(_finder, findsNothing);
    expect(isClosed, isTrue);
    expect(find.text('Home').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final side in DismissiblePageSide.values) {
    testWidgets('a persistent sheet that left has no semantics, side: $side',
        (tester) async {
      final handle = tester.ensureSemantics();
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                DismissibleSheet(
                  onDismissed: () {},
                  side: side,
                  sheetController: controller,
                  semanticLabel: 'Sheet',
                  detents: const [_low],
                  builder: (_, controller) => Material(
                    child: ListView(
                      controller: controller,
                      children: [
                        TextButton(
                          onPressed: () {},
                          child: const Text('Inside'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('Inside'), findsOne);

      controller.dismiss();
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('Inside'), findsNothing);
      expect(find.semantics.byLabel('Sheet'), findsNothing);

      controller.animateTo(_low);
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('Inside'), findsOne);
      handle.dispose();
    });
  }

  testWidgets('a persistent sheet that left cannot be focused until it is back',
      (tester) async {
    final controller = DismissibleSheetController();
    addTearDown(controller.dispose);
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              TextButton(onPressed: () {}, child: const Text('Behind')),
              DismissibleSheet(
                onDismissed: () {},
                sheetController: controller,
                detents: const [_low, _full],
                builder: (_, __) => Material(
                  key: _sheet,
                  child: TextButton(
                    focusNode: node,
                    onPressed: () {},
                    child: const Text('Inside'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<bool> tabReachesIt() async {
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        if (node.hasFocus) return true;
      }
      return false;
    }

    expect(await tabReachesIt(), isTrue);
    controller.dismiss();
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);
    expect(await tabReachesIt(), isFalse);

    controller.animateTo(_low);
    await tester.pumpAndSettle();
    expect(await tabReachesIt(), isTrue);
  });

  for (final hasList in [true, false]) {
    testWidgets('a wheel outside the drag region leaves it, list: $hasList',
        (tester) async {
      final home = await _pumpHome(tester);
      late ScrollController list;
      home.showDismissibleSheet<void>(
        detents: const [_low, _full],
        gesture: const DismissiblePageGesture.sheet(
          dragRegion: DismissiblePageDragRegion.edge(
            DismissiblePageSide.up,
            40,
          ),
        ),
        builder: (_, controller) {
          list = controller;
          return Material(
            key: _sheet,
            child: hasList
                ? ListView.builder(
                    controller: controller,
                    itemExtent: 50,
                    itemCount: 50,
                    itemBuilder: (_, index) => Text('Item $index'),
                  )
                : const SizedBox.expand(),
          );
        },
      );
      await tester.pumpAndSettle();

      Future<void> scrollAt(double y) async {
        final pointer = TestPointer(1, PointerDeviceKind.mouse)
          ..hover(Offset(400, y));
        await tester.sendEventToBinding(pointer.scroll(const Offset(0, 50)));
        await tester.pumpAndSettle();
      }

      await scrollAt(550);
      expect(_visible(tester), 200);
      if (hasList) expect(list.offset, 50);
      await scrollAt(420);
      expect(_visible(tester), 540);
    });
  }

  testWidgets(
    'the back gesture leaves the sheet to a navigator only while it is there',
    (tester) async {
      final home = await _pumpHome(tester);
      final isNested = ValueNotifier(true);
      addTearDown(isNested.dispose);
      final navigator = GlobalKey<NavigatorState>();
      home.showDismissibleSheet<void>(
        builder: (_, __) => Material(
          key: _sheet,
          child: SizedBox(
            height: 300,
            child: ValueListenableBuilder(
              valueListenable: isNested,
              builder: (_, value, __) => value
                  ? Navigator(
                      key: navigator,
                      onGenerateRoute: (_) => MaterialPageRoute<void>(
                        builder: (_) => const Text('One'),
                      ),
                    )
                  : const Text('Tab'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Text('Two')),
      );
      await tester.pumpAndSettle();
      final width = tester.getRect(_finder).width;

      Future<bool> followsBack() async {
        final event = {
          'touchOffset': [5.0, 300.0],
          'progress': 0.0,
          'swipeEdge': 0,
        };
        await _sendBack(tester, 'startBackGesture', event);
        await _sendBack(
          tester,
          'updateBackGestureProgress',
          {...event, 'progress': 0.6},
        );
        await tester.pump();
        final follows = tester.getRect(_finder).width < width;
        await _sendBack(tester, 'cancelBackGesture');
        await tester.pumpAndSettle();
        return follows;
      }

      expect(await followsBack(), isFalse);
      isNested.value = false;
      await tester.pumpAndSettle();
      expect(await followsBack(), isTrue);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('a stretch lays the content out once per frame', (tester) async {
    final home = await _pumpHome(tester);
    var layouts = 0;
    home.showDismissibleSheet<void>(
      builder: (_, __) => Material(
        key: _sheet,
        child: _LayoutCounter(
          onLayout: () => layouts++,
          child: const SizedBox(height: 300),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(400, 400));
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump(_frame);
    for (var i = 0; i < 10; i++) {
      layouts = 0;
      await gesture.moveBy(const Offset(0, -5));
      await tester.pump(_frame);
      expect(layouts, 1);
    }
    expect(_visible(tester), greaterThan(300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_visible(tester), 300);
  });
}
