import 'dart:async';
import 'dart:math';

import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = Duration(milliseconds: 16);
const _vertical = DismissiblePageDismissDirection.vertical;
const _down = DismissiblePageDismissDirection.down;
const _all = DismissiblePageDismissDirection.all;

/// Moves [gesture] through [steps], one per frame, with matching timestamps.
Future<Duration> _move(
  WidgetTester tester,
  TestGesture gesture,
  Iterable<Offset> steps, {
  Duration from = Duration.zero,
}) async {
  var time = from;
  for (final step in steps) {
    time += _frame;
    await gesture.moveBy(step, timeStamp: time);
    await tester.pump(_frame);
  }
  return time;
}

List<Offset> _steps(int count, double dx, double dy) =>
    List.filled(count, Offset(dx, dy));

Widget _list(ScrollController? controller, [ScrollPhysics? physics]) =>
    ListView.builder(
      controller: controller,
      physics: physics,
      itemCount: 40,
      itemExtent: 100,
      itemBuilder: (_, index) => Text('Item $index'),
    );

/// Shows a page on top of route A, on top of home.
Future<void> _pushOverA(WidgetTester tester, WidgetBuilder page) async {
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(navigatorKey: navigator, home: const Text('home')),
  );
  unawaited(
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Text('A')),
    ),
  );
  await tester.pumpAndSettle();
  unawaited(
    navigator.currentState!.push(TransparentRoute<void>(builder: page)),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('a scrollbar thumb', () {
    for (final own in [true, false]) {
      testWidgets(
        'scrolls the list only, ${own ? "page's" : 'plain'} controller',
        (tester) async {
          final pageController = DismissiblePageScrollController();
          final plain = ScrollController();
          addTearDown(pageController.dispose);
          addTearDown(plain.dispose);
          final controller = own ? pageController : plain;
          var furthest = 0.0;
          var dismissed = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: DismissiblePage(
                controller: own ? pageController : null,
                direction: _vertical,
                onDragUpdate: (details) => furthest = details.offset.dy,
                onDismissed: () => dismissed++,
                child: Scrollbar(
                  controller: controller,
                  thumbVisibility: true,
                  child: _list(controller),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final thumb = await tester.startGesture(const Offset(796, 40));
          await tester.pump(const Duration(milliseconds: 200));
          for (var i = 0; i < 10; i++) {
            await thumb.moveBy(const Offset(0, 5));
            await tester.pump(_frame);
          }
          expect(controller.offset, greaterThan(100), reason: 'grabbed');
          for (var i = 0; i < 14; i++) {
            await thumb.moveBy(const Offset(0, -5));
            await tester.pump(_frame);
          }
          await thumb.up();
          await tester.pumpAndSettle();
          expect(furthest, 0);
          expect(dismissed, 0);
          expect(controller.offset, 0);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    }
  });

  group('a replaced controller', () {
    testWidgets('still lets its list dismiss the page', (tester) async {
      final first = DismissiblePageScrollController();
      final second = DismissiblePageScrollController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      var dismissed = 0;
      Widget app(DismissiblePageScrollController controller) => MaterialApp(
            home: DismissiblePage(
              controller: controller,
              direction: _vertical,
              onDismissed: () => dismissed++,
              child: _list(controller),
            ),
          );
      await tester.pumpWidget(app(first));
      await tester.pumpWidget(app(second));
      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, 400),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(dismissed, 1);
    });

    testWidgets('works for a list that inherits it', (tester) async {
      final controller = DismissiblePageScrollController();
      addTearDown(controller.dispose);
      var dismissed = 0;
      Widget app(DismissiblePageScrollController? controller) => MaterialApp(
            home: DismissiblePage(
              controller: controller,
              direction: _vertical,
              onDismissed: () => dismissed++,
              child: ListView(
                primary: true,
                children: const [SizedBox(height: 3000)],
              ),
            ),
          );
      await tester.pumpWidget(app(null));
      await tester.pumpWidget(app(controller));
      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, 400),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(dismissed, 1);
    });

    for (final listFollows in [true, false]) {
      testWidgets(
        'during a drag does not strand the page, '
        'list ${listFollows ? 'follows' : 'keeps the old one'}',
        (tester) async {
          final first = DismissiblePageScrollController();
          final second = DismissiblePageScrollController();
          addTearDown(first.dispose);
          addTearDown(second.dispose);
          var offset = Offset.zero;
          var starts = 0;
          var ends = 0;
          Widget app(
            DismissiblePageScrollController page,
            DismissiblePageScrollController list,
          ) =>
              MaterialApp(
                home: DismissiblePage(
                  controller: page,
                  direction: _vertical,
                  onDragStart: () => starts++,
                  onDragEnd: () => ends++,
                  onDragCancel: () => ends++,
                  onDragUpdate: (details) => offset = details.offset,
                  onDismissed: () {},
                  child: _list(list),
                ),
              );
          await tester.pumpWidget(app(first, first));
          final finger = await tester.startGesture(const Offset(200, 200));
          await _move(tester, finger, _steps(10, 0, 10));
          expect(offset.dy, greaterThan(20));
          await tester.pumpWidget(app(second, listFollows ? second : first));
          await finger.up();
          await tester.pumpAndSettle();
          expect(offset, Offset.zero);
          expect((starts, ends), (1, 1));
        },
      );
    }
  });

  testWidgets('a list that leaves the page mid-drag lets it go back',
      (tester) async {
    final pageController = DismissiblePageScrollController();
    final other = DismissiblePageScrollController();
    addTearDown(pageController.dispose);
    addTearDown(other.dispose);
    var offset = Offset.zero;
    var starts = 0;
    var ends = 0;
    var dismissed = 0;
    Widget app(DismissiblePageScrollController list) => MaterialApp(
          home: DismissiblePage(
            controller: pageController,
            direction: _vertical,
            onDragStart: () => starts++,
            onDragEnd: () => ends++,
            onDragCancel: () => ends++,
            onDragUpdate: (details) => offset = details.offset,
            onDismissed: () => dismissed++,
            child: _list(list),
          ),
        );
    await tester.pumpWidget(app(pageController));
    final finger = await tester.startGesture(const Offset(200, 200));
    await _move(tester, finger, _steps(10, 0, 10));
    expect(offset.dy, greaterThan(20));
    await tester.pumpWidget(app(other));
    await finger.up();
    await tester.pumpAndSettle();
    expect(offset, Offset.zero);
    expect((starts, ends, dismissed), (1, 1, 0));
  });

  for (final kind in [PointerDeviceKind.touch, null]) {
    testWidgets('a drag started from code, kind $kind', (tester) async {
      final controller = DismissiblePageScrollController();
      addTearDown(controller.dispose);
      var furthest = 0.0;
      await tester.pumpWidget(
        MaterialApp(
          home: DismissiblePage(
            controller: controller,
            direction: _vertical,
            onDragUpdate: (details) =>
                furthest = max(furthest, details.offset.dy),
            onDismissed: () {},
            child: _list(controller),
          ),
        ),
      );
      final drag = controller.position.drag(
        DragStartDetails(globalPosition: const Offset(200, 200), kind: kind),
        () {},
      );
      for (var i = 0; i < 5; i++) {
        drag.update(
          DragUpdateDetails(
            globalPosition: Offset(200, 210.0 + i * 10),
            delta: const Offset(0, 10),
            primaryDelta: 10,
          ),
        );
      }
      drag.end(DragEndDetails(primaryVelocity: 0));
      await tester.pumpAndSettle();
      // Without a kind it looks like a scrollbar thumb.
      expect(furthest, kind == null ? 0 : greaterThan(20));
    });
  }

  testWidgets('a direction that becomes none mid-drag lets the page go back',
      (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var offset = Offset.zero;
    var starts = 0;
    var ends = 0;
    Widget app(DismissiblePageDismissDirection direction) => MaterialApp(
          home: DismissiblePage(
            direction: direction,
            onDragStart: () => starts++,
            onDragEnd: () => ends++,
            onDragCancel: () => ends++,
            onDragUpdate: (details) => offset = details.offset,
            onDismissed: () {},
            child: _list(controller),
          ),
        );
    await tester.pumpWidget(app(_vertical));
    final finger = await tester.startGesture(const Offset(200, 200));
    await _move(tester, finger, _steps(10, 0, 10));
    expect(offset.dy, greaterThan(20));
    await tester.pumpWidget(app(DismissiblePageDismissDirection.none));
    await finger.up();
    await tester.pumpAndSettle();
    expect(offset, Offset.zero);
    expect((starts, ends), (1, 1));
  });

  group('a page whose route already leaves', () {
    testWidgets('ignores a confirmation that arrives late', (tester) async {
      final answer = Completer<bool>();
      await _pushOverA(
        tester,
        (context) => DismissiblePage(
          onWillDismiss: () => answer.future,
          onDismissed: () => Navigator.of(context).pop(),
          child: const SizedBox.expand(),
        ),
      );
      await tester.drag(find.byType(DismissiblePage), const Offset(0, 300));
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      answer.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('ignores dismiss()', (tester) async {
      late DismissiblePageHandle handle;
      var dismissed = 0;
      await _pushOverA(
        tester,
        (context) => DismissiblePage(
          onDismissed: () {
            dismissed++;
            Navigator.of(context).pop();
          },
          child: Builder(
            builder: (context) {
              handle = DismissiblePage.of(context);
              return const SizedBox.expand();
            },
          ),
        ),
      );
      await tester.drag(find.byType(DismissiblePage), const Offset(0, 300));
      await tester.pump(const Duration(milliseconds: 50));
      handle.dismiss();
      await tester.pumpAndSettle();
      expect(dismissed, 1);
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('also when it is inside a nested navigator', (tester) async {
      late DismissiblePageHandle handle;
      var dismissed = 0;
      await _pushOverA(
        tester,
        (outer) => Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => DismissiblePage(
              onDismissed: () {
                dismissed++;
                Navigator.of(outer).pop();
              },
              child: Builder(
                builder: (context) {
                  handle = DismissiblePage.of(context);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );
      await tester.drag(find.byType(DismissiblePage), const Offset(0, 300));
      await tester.pump(const Duration(milliseconds: 50));
      handle.dismiss();
      await tester.pumpAndSettle();
      expect(dismissed, 1);
    });

    testWidgets('but a dialog above the page does not count', (tester) async {
      var dismissed = 0;
      await _pushOverA(
        tester,
        (context) => DismissiblePage(
          onWillDismiss: () async =>
              await showDialog<bool>(
                context: context,
                builder: (dialog) => TextButton(
                  onPressed: () => Navigator.of(dialog).pop(true),
                  child: const Text('discard'),
                ),
              ) ??
              false,
          onDismissed: () {
            dismissed++;
            Navigator.of(context).pop();
          },
          child: const SizedBox.expand(),
        ),
      );
      await tester.drag(find.byType(DismissiblePage), const Offset(0, 300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('discard'));
      await tester.pumpAndSettle();
      expect(dismissed, 1);
      expect(find.text('A'), findsOneWidget);
    });
  });

  group('listeners hear that a drag ended', () {
    Future<void> pump(
      WidgetTester tester, {
      FutureOr<bool> Function()? onWillDismiss,
      void Function(DismissiblePageHandle handle)? onHandle,
    }) =>
        tester.pumpWidget(
          MaterialApp(
            home: DismissiblePage(
              direction: _down,
              onWillDismiss: onWillDismiss,
              onDismissed: () {},
              child: Builder(
                builder: (context) {
                  final page = DismissiblePage.of(context);
                  onHandle?.call(page);
                  return ListenableBuilder(
                    listenable: page,
                    builder: (_, __) =>
                        Text(page.isDragging ? 'dragging' : 'at rest'),
                  );
                },
              ),
            ),
          ),
        );

    testWidgets('at the origin', (tester) async {
      await pump(tester);
      final finger = await tester.startGesture(const Offset(400, 100));
      await finger.moveBy(const Offset(0, 200));
      await finger.moveBy(const Offset(0, -200));
      await tester.pump();
      expect(find.text('dragging'), findsOneWidget);
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('at rest'), findsOneWidget);
    });

    testWidgets('by a cancel at the origin', (tester) async {
      await pump(tester);
      final finger = await tester.startGesture(const Offset(400, 100));
      await finger.moveBy(const Offset(0, 200));
      await finger.moveBy(const Offset(0, -200));
      await tester.pump();
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(find.text('at rest'), findsOneWidget);
    });

    testWidgets('while a confirmation is pending', (tester) async {
      await pump(tester, onWillDismiss: () => Completer<bool>().future);
      final finger = await tester.startGesture(const Offset(400, 100));
      await finger.moveBy(const Offset(0, 300));
      await tester.pump();
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('at rest'), findsOneWidget);
    });

    testWidgets('after a dismissal that leaves the page', (tester) async {
      await pump(tester);
      final finger = await tester.startGesture(const Offset(400, 100));
      await finger.moveBy(const Offset(0, 300));
      await tester.pump();
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('at rest'), findsOneWidget);
    });

    testWidgets('by dismiss() with a pending confirmation', (tester) async {
      late DismissiblePageHandle handle;
      await pump(
        tester,
        onWillDismiss: () => Completer<bool>().future,
        onHandle: (value) => handle = value,
      );
      final finger = await tester.startGesture(const Offset(400, 100));
      await finger.moveBy(const Offset(0, 200));
      await tester.pump();
      handle.dismiss();
      await tester.pumpAndSettle();
      expect(find.text('at rest'), findsOneWidget);
      await finger.up();
    });
  });

  for (final own in [true, false]) {
    testWidgets(
      'pushing a list back up does not dismiss sideways, '
      "${own ? "page's" : 'plain'} controller",
      (tester) async {
        final plain = ScrollController();
        final pageController = DismissiblePageScrollController();
        addTearDown(plain.dispose);
        addTearDown(pageController.dispose);
        var offset = Offset.zero;
        var dismissed = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: DismissiblePage(
              controller: own ? pageController : null,
              // ignore: avoid_redundant_argument_values
              direction: _all,
              onDragUpdate: (details) => offset = details.offset,
              onDismissed: () => dismissed++,
              child: _list(
                own ? pageController : plain,
                const ClampingScrollPhysics(),
              ),
            ),
          ),
        );
        final sideways = await tester.startGesture(const Offset(200, 200));
        final time = await _move(tester, sideways, [
          ..._steps(20, 20, 0),
          ..._steps(10, -10, 0),
        ]);
        await sideways.up(timeStamp: time);
        await tester.pump();
        await tester.pump(_frame);
        expect(dismissed, 0, reason: 'the retreat cancels');
        expect(offset.dx, greaterThan(144), reason: 'past the threshold');

        final finger = await tester.startGesture(const Offset(400, 200));
        await finger.moveBy(const Offset(0, 30));
        await finger.moveBy(const Offset(0, 30));
        await finger.moveBy(const Offset(0, -60));
        expect(dismissed, 0);
        await finger.up();
        await tester.pumpAndSettle();
        expect(dismissed, 0);
        expect(offset, Offset.zero);
      },
    );
  }

  testWidgets('onWillDismiss that throws lets the page go back',
      (tester) async {
    var offset = Offset.zero;
    await tester.pumpWidget(
      MaterialApp(
        home: DismissiblePage(
          onDismissed: () {},
          onWillDismiss: () => throw StateError('no answer'),
          onDragUpdate: (details) => offset = details.offset,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.drag(find.byType(DismissiblePage), const Offset(0, 300));
    expect(tester.takeException(), isStateError);
    await tester.pumpAndSettle();
    expect(offset, Offset.zero);
  });

  group('a page smaller than the space it is given', () {
    Future<void> pull(WidgetTester tester, double distance) async {
      final finger = await tester.startGesture(const Offset(400, 420));
      await finger.moveBy(Offset(0, distance));
      await finger.up();
      await tester.pumpAndSettle();
    }

    testWidgets('measures thresholds on itself', (tester) async {
      var dismissed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: DismissiblePage(
              direction: _down,
              onDismissed: () => dismissed++,
              child: const SizedBox(width: 800, height: 200),
            ),
          ),
        ),
      );
      await pull(tester, 40); // 28 of 36 px
      expect(dismissed, 0);
      await pull(tester, 70); // 49 of 36 px
      expect(dismissed, 1);
    });

    testWidgets('still leaves the screen', (tester) async {
      var offset = Offset.zero;
      late DismissiblePageHandle handle;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: DismissiblePage(
              direction: _down,
              onDragUpdate: (details) => offset = details.offset,
              onDismissed: () {},
              child: Builder(
                builder: (context) {
                  handle = DismissiblePage.of(context);
                  return const SizedBox(width: 800, height: 200);
                },
              ),
            ),
          ),
        ),
      );
      handle.dismiss();
      await tester.pumpAndSettle();
      expect(offset.dy, greaterThanOrEqualTo(400));
    });

    testWidgets('can have no height limit', (tester) async {
      var dismissed = 0;
      var offset = Offset.zero;
      late DismissiblePageHandle handle;
      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              DismissiblePage(
                direction: _down,
                onDragUpdate: (details) => offset = details.offset,
                onDismissed: () => dismissed++,
                child: Builder(
                  builder: (context) {
                    handle = DismissiblePage.of(context);
                    return const SizedBox(width: 800, height: 300);
                  },
                ),
              ),
            ],
          ),
        ),
      );
      final finger = await tester.startGesture(const Offset(400, 50));
      await finger.moveBy(const Offset(0, 200));
      await finger.up();
      await tester.pumpAndSettle();
      expect(dismissed, 1);
      handle.dismiss();
      await tester.pumpAndSettle();
      expect(offset.isFinite, isTrue);
      expect(offset.dy, greaterThanOrEqualTo(600));
    });
  });

  group('a flick back', () {
    Future<List<double>> flickBack(
      WidgetTester tester,
      DismissiblePageRebound rebound,
    ) async {
      final positions = <double>[];
      await tester.pumpWidget(
        MaterialApp(
          home: DismissiblePage(
            direction: _down,
            motion: DismissiblePageMotion(rebound: rebound),
            onDismissed: () {},
            onDragUpdate: (details) => positions.add(details.offset.dy),
            child: const SizedBox.expand(),
          ),
        ),
      );
      final finger = await tester.startGesture(const Offset(400, 100));
      final time = await _move(tester, finger, [
        ..._steps(5, 0, 50),
        ..._steps(3, 0, -70),
      ]);
      await finger.up(timeStamp: time);
      await tester.pump();
      return positions;
    }

    for (final ratio in [1.0, 1.5]) {
      testWidgets('does not overshoot with damping $ratio', (tester) async {
        final positions = await flickBack(
          tester,
          DismissiblePageRebound.spring(dampingRatio: ratio),
        );
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 8));
        }
        expect(positions, everyElement(greaterThanOrEqualTo(-0.5)));
        await tester.pumpAndSettle();
        expect(positions.last, 0);
      });
    }

    testWidgets('that overshoots can be grabbed without a jump',
        (tester) async {
      final positions = await flickBack(
        tester,
        const DismissiblePageRebound.bouncy(),
      );
      while (positions.last > -20) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      final before = positions.last;
      final finger = await tester.startGesture(const Offset(400, 300));
      await _move(tester, finger, _steps(20, 0, 1));
      for (var i = positions.indexOf(before) + 1; i < positions.length; i++) {
        expect((positions[i] - positions[i - 1]).abs(), lessThan(20));
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(positions.last, 0);
    });
  });

  group('moving back after a diagonal drag', () {
    for (final dy in [17.0, 0.0]) {
      testWidgets('cancels, dy $dy', (tester) async {
        tester.view
          ..physicalSize = const Size(400, 800)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        var dismissed = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: DismissiblePage(
              onDismissed: () => dismissed++,
              child: const SizedBox.expand(),
            ),
          ),
        );
        final finger = await tester.startGesture(const Offset(20, 100));
        final time = await _move(tester, finger, [
          ..._steps(10, 26, dy),
          ..._steps(8, -15, 0),
        ]);
        await finger.up(timeStamp: time);
        await tester.pumpAndSettle();
        expect(dismissed, 0);
      });
    }

    testWidgets('does not stop a clear fling on the other axis',
        (tester) async {
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var dismissed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: DismissiblePage(
            onDismissed: () => dismissed++,
            child: const SizedBox.expand(),
          ),
        ),
      );
      final finger = await tester.startGesture(const Offset(20, 100));
      final time = await _move(tester, finger, [
        ..._steps(10, 15, 10),
        ..._steps(6, -7, 45),
      ]);
      await finger.up(timeStamp: time);
      await tester.pumpAndSettle();
      expect(dismissed, 1);
    });
  });

  group('nested pages', () {
    Future<({int inner, int outer})> pull(
      WidgetTester tester, {
      required DismissiblePageDismissDirection inner,
      FutureOr<bool> Function()? onWillDismissInner,
      int times = 1,
    }) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      var innerCount = 0;
      var outerCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: DismissiblePage(
            onDismissed: () => outerCount++,
            child: DismissiblePage(
              direction: inner,
              onWillDismiss: onWillDismissInner,
              onDismissed: () => innerCount++,
              child: _list(controller),
            ),
          ),
        ),
      );
      for (var i = 0; i < times; i++) {
        final finger = await tester.startGesture(const Offset(400, 100));
        await _move(tester, finger, _steps(20, 0, 20));
        await finger.up();
        await tester.pumpAndSettle();
      }
      return (inner: innerCount, outer: outerCount);
    }

    testWidgets('only the inner one is dismissed', (tester) async {
      final result = await pull(tester, inner: _all);
      expect(result, (inner: 1, outer: 0));
    });

    testWidgets('not the outer one while the inner one waits', (tester) async {
      final result = await pull(
        tester,
        inner: _all,
        onWillDismissInner: () => Completer<bool>().future,
        times: 2,
      );
      expect(result, (inner: 0, outer: 0));
    });

    testWidgets('the outer one follows what the inner one refuses',
        (tester) async {
      final result = await pull(
        tester,
        inner: DismissiblePageDismissDirection.horizontal,
      );
      expect(result, (inner: 0, outer: 1));
    });
  });

  group('a cancelled finger', () {
    Future<List<Offset>> pump(WidgetTester tester, Widget child) async {
      final offsets = [Offset.zero];
      await tester.pumpWidget(
        MaterialApp(
          home: DismissiblePage(
            direction: _down,
            onDismissed: () => offsets.add(Offset.infinite),
            onDragUpdate: (details) => offsets.add(details.offset),
            child: child,
          ),
        ),
      );
      return offsets;
    }

    for (final withList in [false, true]) {
      testWidgets(
          'that does not hold the page leaves it, '
          '${withList ? 'list' : 'page'}', (tester) async {
        final offsets = await pump(
          tester,
          withList ? _list(null) : const SizedBox.expand(),
        );
        final a = await tester.startGesture(const Offset(200, 100), pointer: 1);
        await a.moveBy(const Offset(0, 100));
        await a.moveBy(const Offset(0, 100));
        final b = await tester.startGesture(const Offset(600, 100), pointer: 2);
        await b.moveBy(const Offset(0, 30));
        await b.moveBy(const Offset(0, 30));
        await a.up();
        final held = offsets.last;
        expect(held.dy, greaterThan(50));
        final c = await tester.startGesture(const Offset(300, 100), pointer: 3);
        await c.cancel();
        await tester.pumpAndSettle();
        expect(offsets.last, held);
        await b.up();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('that holds the page last sends it back', (tester) async {
      final offsets = await pump(tester, const SizedBox.expand());
      final a = await tester.startGesture(const Offset(200, 100), pointer: 1);
      await a.moveBy(const Offset(0, 200));
      final b = await tester.startGesture(const Offset(600, 100), pointer: 2);
      await b.moveBy(const Offset(0, 50));
      await a.up();
      await b.cancel();
      await tester.pumpAndSettle();
      expect(offsets.last, Offset.zero);
      expect(offsets, isNot(contains(Offset.infinite)));
    });
  });
}
