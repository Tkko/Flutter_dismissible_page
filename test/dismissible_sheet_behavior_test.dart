import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _half = DismissibleSheetDetent.fraction(0.5);
const _full = DismissibleSheetDetent.fraction(0.9);

// The test screen is 800 x 600.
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

double _top(WidgetTester tester) => tester.getTopLeft(find.byKey(_sheet)).dy;

double _barrierAlpha(WidgetTester tester) =>
    tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).last.color!.a;

Future<BuildContext> _pumpHome(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Text('Home'))),
  );
  return tester.element(find.text('Home'));
}

void main() {
  group('a shadow of the content', () {
    for (final (radius, clip) in [
      (BorderRadius.zero, Clip.none),
      (BorderRadiusDirectional.zero, Clip.none),
      (null, Clip.antiAlias),
      (BorderRadius.circular(8), Clip.antiAlias),
    ]) {
      testWidgets('with $radius is clipped: ${clip != Clip.none}',
          (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: DismissibleSheet(
              style: DismissibleSheetStyle(
                borderRadius: radius,
              ),
              detents: const [_low],
              builder: (_, __) => const Material(key: _sheet, elevation: 20),
            ),
          ),
        );
        final clips = tester.widgetList<ClipRRect>(
          find.ancestor(
            of: find.byKey(_sheet),
            matching: find.byType(ClipRRect),
          ),
        );
        expect(clips.single.clipBehavior, clip);
      });
    }
  });

  for (final how in ['a tap outside', 'the controller', 'dismiss']) {
    testWidgets('$how closes it straight away, like Navigator.pop',
        (tester) async {
      final home = await _pumpHome(tester);
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      home.showDismissibleSheet<void>(
        sheetController: controller,
        builder: (_, c) => _list(c),
      );
      await tester.pumpAndSettle();
      switch (how) {
        case 'a tap outside':
          await tester.tapAt(const Offset(400, 20));
        case 'the controller':
          controller.dismiss();
        default:
          DismissiblePage.dismiss(tester.element(find.text('Item 1')));
      }
      await tester.pump();
      var last = _top(tester);
      expect(last, _fullTop);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(_top(tester), greaterThan(last));
        last = _top(tester);
      }
      await tester.pump(const Duration(milliseconds: 20));
      expect(
        find.byKey(_sheet).evaluate().isEmpty || _top(tester) >= 600,
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
    });
  }

  testWidgets('goes back when a field behind it takes the keyboard',
      (tester) async {
    addTearDown(tester.view.reset);
    final behind = FocusNode();
    final first = FocusNode();
    final second = FocusNode();
    addTearDown(behind.dispose);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              TextField(focusNode: behind),
              DismissibleSheet(
                detents: const [DismissibleSheetDetent.pixels(100), _full],
                builder: (_, __) => Material(
                  key: _sheet,
                  child: Column(
                    children: [
                      TextField(focusNode: first),
                      TextField(focusNode: second),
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
    first.requestFocus();
    // 200 logical pixels.
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    await tester.pumpAndSettle();
    expect(_top(tester), 0);
    // Not for another field of its own.
    second.requestFocus();
    await tester.pumpAndSettle();
    expect(_top(tester), 0);
    behind.requestFocus();
    await tester.pumpAndSettle();
    expect(_top(tester), 300);
    first.requestFocus();
    await tester.pumpAndSettle();
    expect(_top(tester), 0);
    first.unfocus();
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(_top(tester), 500);
  });

  group('screen readers', () {
    (bool, bool) steps(WidgetTester tester) {
      final data = tester
          .getSemantics(find.bySemanticsLabel('Sheet'))
          .getSemanticsData();
      return (
        data.hasAction(SemanticsAction.increase),
        data.hasAction(SemanticsAction.decrease),
      );
    }

    testWidgets('only step to a detent that is there', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        semanticLabel: 'Sheet',
        sheetController: controller,
        detents: const [_low, _half, _full],
        builder: (_, c) => _list(c),
      );
      await tester.pumpAndSettle();
      expect(steps(tester), (true, false));
      controller.animateTo(_half);
      await tester.pumpAndSettle();
      expect(_top(tester), _halfTop);
      expect(steps(tester), (true, true));
      controller.animateTo(_full);
      await tester.pumpAndSettle();
      expect(steps(tester), (false, true));
      handle.dispose();
    });

    testWidgets('cannot resize it without enableDrag', (tester) async {
      final handle = tester.ensureSemantics();
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        semanticLabel: 'Sheet',
        enableDrag: false,
        detents: const [_low, _half, _full],
        initialDetent: _half,
        builder: (_, c) => _list(c),
      );
      await tester.pumpAndSettle();
      expect(steps(tester), (false, false));
      handle.dispose();
    });
  });

  group('DismissiblePageGesture.sheet', () {
    for (final (name, gesture, closes) in [
      ('is the default', null, false),
      (
        'keeps the defaults of a sheet',
        const DismissiblePageGesture.sheet(
          dragRegion: DismissiblePageDragRegion.edge(
            DismissiblePageSide.up,
            200,
          ),
        ),
        false,
      ),
      ('is not that of a page', const DismissiblePageGesture(), true),
    ]) {
      testWidgets(name, (tester) async {
        final home = await _pumpHome(tester);
        if (gesture == null) {
          home.showDismissibleSheet<void>(builder: (_, c) => _list(c));
        } else {
          home.showDismissibleSheet<void>(
            gesture: gesture,
            builder: (_, c) => _list(c),
          );
        }
        await tester.pumpAndSettle();
        // A slow pull by a quarter of the sheet.
        final pull = await tester.startGesture(const Offset(400, 100));
        for (var i = 0; i < 20; i++) {
          await pull.moveBy(const Offset(0, 7));
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(_top(tester), greaterThan(_fullTop + 100));
        await tester.pump(const Duration(milliseconds: 300));
        await pull.moveBy(Offset.zero);
        await pull.up();
        await tester.pumpAndSettle();
        expect(find.byKey(_sheet), closes ? findsNothing : findsOneWidget);
      });
    }

    test('has the values of a sheet', () {
      const gesture = DismissiblePageGesture.sheet();
      expect(
        gesture.dismissThresholds,
        {for (final side in DismissiblePageSide.values) side: 0.35},
      );
      expect(gesture.flingVelocity, 700);
      expect(gesture.flingMinDistance, 0.05);
    });
  });

  for (final (side, moves) in [
    (DismissiblePageSide.end, false),
    (DismissiblePageSide.down, true),
  ]) {
    testWidgets(
        'scaleBackground with heroes at ${side.name} moves a page: $moves',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, __, ___) => const Scaffold(body: Text('Home')),
            transitionsBuilder: (_, __, secondary, child) => SlideTransition(
              position: Tween(begin: Offset.zero, end: const Offset(-0.3, 0))
                  .animate(secondary),
              child: child,
            ),
          ),
        ),
      );
      final home = tester.element(find.text('Home'));
      final before = tester.getTopLeft(find.text('Home'));
      home.showDismissibleSheet<void>(
        side: side,
        enableHeroes: true,
        style: const DismissibleSheetStyle(
          scaleBackground: true,
        ),
        builder: (_, __) => const SizedBox.square(dimension: 200),
      );
      await tester.pumpAndSettle();
      final after = tester.getTopLeft(find.text('Home'));
      expect(after, moves ? isNot(before) : before);
    });
  }

  group('a sheet that is first built below another page', () {
    Future<void> uncover(WidgetTester tester, Page<void> sheet) async {
      var isCovered = true;
      late StateSetter setState;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (_, set) {
              setState = set;
              return Navigator(
                pages: [
                  const MaterialPage<void>(child: Text('Home')),
                  sheet,
                  if (isCovered)
                    const MaterialPage<void>(
                      key: ValueKey('cover'),
                      child: Scaffold(body: Text('Details')),
                    ),
                ],
                onDidRemovePage: (_) {},
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      setState(() => isCovered = false);
      await tester.pumpAndSettle();
    }

    testWidgets('reports its moves to the controller', (tester) async {
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      await uncover(
        tester,
        MaterialPage<void>(
          key: const ValueKey('sheet'),
          child: DismissibleSheet(
            sheetController: controller,
            detents: const [_low, _full],
            builder: (_, c) => _list(c),
          ),
        ),
      );
      final extents = <double>[];
      controller
        ..addListener(() => extents.add(controller.extent))
        ..animateTo(_full);
      await tester.pumpAndSettle();
      expect(extents.length, greaterThan(2));
      expect(extents.last, 540);
    });

    testWidgets('fades its barrier with a drag', (tester) async {
      await uncover(
        tester,
        DismissibleSheetPage<void>(
          key: const ValueKey('sheet'),
          builder: (_, c) => _list(c),
        ),
      );
      final before = _barrierAlpha(tester);
      final pull = await tester.startGesture(const Offset(400, 100));
      await pull.moveBy(const Offset(0, 30));
      await pull.moveBy(const Offset(0, 100));
      await tester.pump();
      expect(_barrierAlpha(tester), lessThan(before));
      await pull.up();
      await tester.pumpAndSettle();
    });
  });

  group('a scrollable without the controller', () {
    for (final physics in const <ScrollPhysics>[
      ClampingScrollPhysics(),
      BouncingScrollPhysics(),
    ]) {
      Future<ScrollController> open(WidgetTester tester, double offset) async {
        final own = ScrollController(initialScrollOffset: offset);
        addTearDown(own.dispose);
        final home = await _pumpHome(tester);
        home.showDismissibleSheet<void>(
          detents: const [_half, _full],
          builder: (_, __) => Material(
            key: _sheet,
            child: ListView.builder(
              controller: own,
              physics: physics,
              itemExtent: 50,
              itemCount: 50,
              itemBuilder: (_, index) => Text('Item $index'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        return own;
      }

      Future<TestGesture> drag(WidgetTester tester, double by) async {
        final gesture = await tester.startGesture(const Offset(400, 400));
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(Offset(0, by / 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
        return gesture;
      }

      for (final offset in [0.0, 500.0]) {
        testWidgets('only scrolls, from $offset, $physics', (tester) async {
          final own = await open(tester, offset);
          for (final by in [-150.0, 100.0, 250.0]) {
            final before = own.offset;
            final gesture = await drag(tester, by);
            expect(_top(tester), _halfTop);
            if (by < 0) expect(own.offset, greaterThan(before));
            await tester.pump(const Duration(milliseconds: 300));
            await gesture.up();
            await tester.pumpAndSettle();
            expect(_top(tester), _halfTop);
          }
        });
      }

      testWidgets('does not close a sheet with a fling, $physics',
          (tester) async {
        await open(tester, 0);
        await tester.flingFrom(
          const Offset(400, 400),
          const Offset(0, 180),
          3000,
        );
        await tester.pumpAndSettle();
        expect(_top(tester), _halfTop);
      });

      testWidgets('leaves a page around the sheet alone, $physics',
          (tester) async {
        final own = ScrollController();
        addTearDown(own.dispose);
        var dismissed = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: DismissiblePage(
              onDismissed: () => dismissed++,
              direction: DismissiblePageDismissDirection.down,
              child: DismissibleSheet(
                detents: const [_half, _full],
                builder: (_, __) => Material(
                  key: _sheet,
                  child: ListView.builder(
                    controller: own,
                    physics: physics,
                    itemExtent: 50,
                    itemCount: 50,
                    itemBuilder: (_, index) => Text('Item $index'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final gesture = await drag(tester, 250);
        expect(_top(tester), _halfTop);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(_top(tester), _halfTop);
        expect(dismissed, 0);
      });
    }

    testWidgets('can be a text field', (tester) async {
      final text = TextEditingController(
        text: List.generate(60, (index) => 'Line $index').join('\n'),
      );
      final scroll = ScrollController();
      addTearDown(text.dispose);
      addTearDown(scroll.dispose);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: const [_half, _full],
        builder: (_, __) => Material(
          key: _sheet,
          child: Align(
            alignment: Alignment.topCenter,
            child: TextField(
              controller: text,
              scrollController: scroll,
              maxLines: 8,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      scroll.jumpTo(600);
      final gesture = await tester.startGesture(const Offset(400, 340));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, 15));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(scroll.offset, lessThan(600));
      expect(_top(tester), _halfTop);
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_top(tester), _halfTop);
    });
  });

  for (final heroes in [false, true]) {
    testWidgets('the barrier fades in from nothing, with heroes: $heroes',
        (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        enableHeroes: heroes,
        style: const DismissibleSheetStyle(
          barrierBlur: 8,
        ),
        builder: (_, c) => _list(c),
      );
      await tester.pump();
      expect(_barrierAlpha(tester), 0);
      expect(
        tester.widget<BackdropFilter>(find.byType(BackdropFilter)).enabled,
        isFalse,
      );
      var last = 0.0;
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(_barrierAlpha(tester), greaterThan(last));
        last = _barrierAlpha(tester);
      }
      await tester.pumpAndSettle();
    });
  }

  group('detents that change during a drag', () {
    for (final content in ['a list', 'no list']) {
      for (final (name, detents) in [
        ('smaller', const [_half, DismissibleSheetDetent.fraction(0.65)]),
        ('larger', const [_half, DismissibleSheetDetent.fraction(1)]),
      ]) {
        testWidgets('keep the sheet under the finger: $content, $name',
            (tester) async {
          var current = const [_half, _full];
          var dismissed = 0;
          late StateSetter setState;
          await tester.pumpWidget(
            MaterialApp(
              home: StatefulBuilder(
                builder: (_, set) {
                  setState = set;
                  return DismissibleSheet(
                    detents: current,
                    onDismissed: () => dismissed++,
                    builder: (_, c) => switch (content) {
                      'a list' => _list(c),
                      _ => const Material(
                          key: _sheet,
                          child: SizedBox.expand(),
                        ),
                    },
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
          final gesture = await tester.startGesture(const Offset(400, 400));
          for (var i = 0; i < 6; i++) {
            await gesture.moveBy(const Offset(0, 10));
            await tester.pump(const Duration(milliseconds: 16));
          }
          final before = _top(tester);
          expect(before, greaterThan(_halfTop));
          setState(() => current = detents);
          await tester.pump(const Duration(milliseconds: 16));
          expect(_top(tester), moreOrLessEquals(before));
          await gesture.moveBy(const Offset(0, 5));
          await tester.pump(const Duration(milliseconds: 16));
          expect(_top(tester), moreOrLessEquals(before + 5));
          await tester.pump(const Duration(milliseconds: 300));
          await gesture.up();
          await tester.pumpAndSettle();
          expect(dismissed, 0);
          expect(_top(tester), _halfTop);
        });
      }
    }
  });

  group('the controller tells its listeners', () {
    late DismissibleSheetController controller;
    late List<(bool, double, DismissibleSheetDetent?)> seen;

    DismissibleSheetController create() {
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      return controller;
    }

    void listen() {
      seen = [];
      controller.addListener(
        () => seen.add(
          (controller.isAttached, controller.extent, controller.detent),
        ),
      );
    }

    Widget app(DismissibleSheetController? controller) => MaterialApp(
          home: controller == null
              ? const SizedBox()
              : DismissibleSheet(
                  sheetController: controller,
                  detents: const [_low, _full],
                  builder: (_, c) => _list(c),
                ),
        );

    testWidgets('when its sheet appears and goes away', (tester) async {
      controller = create();
      listen();
      await tester.pumpWidget(app(controller));
      await tester.pumpAndSettle();
      expect(seen.last, (true, 200.0, _low));
      await tester.pumpWidget(app(null));
      await tester.pumpAndSettle();
      expect(seen.last, (false, 0.0, null));
    });

    testWidgets('when it is given to a sheet on screen', (tester) async {
      final old = create();
      await tester.pumpWidget(app(old));
      await tester.pumpAndSettle();
      var oldIsAttached = true;
      old.addListener(() => oldIsAttached = old.isAttached);
      controller = create();
      listen();
      await tester.pumpWidget(app(controller));
      expect(seen, [(true, 200.0, _low)]);
      expect(oldIsAttached, isFalse);
    });

    testWidgets('when a modal sheet is popped', (tester) async {
      controller = create();
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        sheetController: controller,
        builder: (_, c) => _list(c),
      );
      await tester.pumpAndSettle();
      listen();
      Navigator.of(home).pop();
      await tester.pumpAndSettle();
      expect(seen.last, (false, 0.0, null));
    });

    testWidgets('unless it is disposed with its sheet', (tester) async {
      final controller = DismissibleSheetController();
      await tester.pumpWidget(app(controller));
      await tester.pumpAndSettle();
      await tester.pumpWidget(app(null));
      controller.dispose();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('the label', () {
    bool? namesRoute(WidgetTester tester) => tester
        .widgetList<Semantics>(find.byType(Semantics))
        .singleWhere((widget) => widget.properties.label == 'Sheet')
        .properties
        .namesRoute;

    testWidgets('names the route of a modal sheet', (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        semanticLabel: 'Sheet',
        builder: (_, c) => _list(c),
      );
      await tester.pumpAndSettle();
      expect(namesRoute(tester), isTrue);
    });

    testWidgets('does not name the page of a persistent one', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            semanticLabel: 'Sheet',
            detents: const [_low],
            builder: (_, c) => _list(c),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(namesRoute(tester), isNot(isTrue));
    });
  });

  for (final canDismiss in [false, true]) {
    testWidgets('it vibrates at the threshold if it can go: $canDismiss',
        (tester) async {
      var haptics = 0;
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') haptics++;
          return null;
        });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            onDismissed: canDismiss ? () {} : null,
            motion: const DismissiblePageMotion(thresholdHaptics: true),
            detents: const [DismissibleSheetDetent.pixels(120), _full],
            builder: (_, __) => const Material(key: _sheet),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(const Offset(400, 500));
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(0, 15));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // Past 35% of the smallest detent in both cases.
      expect(_top(tester), greaterThan(480 + 42));
      expect(haptics, canDismiss ? 1 : 0);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  }
}
