import 'dart:async';

import 'package:dismissible_page/dismissible_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

const _start = Offset(200, 300);
const _dragSensitivity = 0.7;

/// How the scrollable relates to the page. Only [pageController] moves the
/// page from the scroll position; the others go through scroll notifications.
enum _Wiring { pageController, scrollableOnlyController, plainController }

class _Rig {
  _Rig(this.tester, this.controller);

  final WidgetTester tester;
  final ScrollController controller;

  double dy = 0;
  double minDy = 0;
  double maxDy = 0;
  bool dismissed = false;

  /// The scroll offset seen out of range while the page was displaced.
  double? overscrollUnderPage;

  double get offset => controller.offset;

  void onDragUpdate(DismissiblePageDragUpdateDetails details) {
    dy = details.offset.dy;
    if (dy < minDy) minDy = dy;
    if (dy > maxDy) maxDy = dy;
    if (dy != 0 && controller.position.outOfRange) {
      overscrollUnderPage = controller.offset;
    }
  }

  Future<void> drag(
    TestGesture gesture,
    double dy, {
    double step = 10,
  }) async {
    final sign = dy < 0 ? -1.0 : 1.0;
    var remaining = dy.abs();
    while (remaining > 0) {
      final d = remaining < step ? remaining : step;
      await gesture.moveBy(Offset(0, sign * d));
      await tester.pump(const Duration(milliseconds: 16));
      remaining -= d;
    }
  }
}

Future<_Rig> _pump(
  WidgetTester tester,
  ScrollPhysics physics, {
  _Wiring wiring = _Wiring.pageController,
  bool reverse = false,
  DismissiblePageDismissDirection direction =
      DismissiblePageDismissDirection.vertical,
  DismissiblePageGesture gesture = const DismissiblePageGesture(),
  FutureOr<bool> Function()? onWillDismiss,
  VoidCallback? onDragStart,
  VoidCallback? onDragEnd,
}) async {
  final controller = wiring == _Wiring.plainController
      ? ScrollController()
      : DismissiblePageScrollController();
  addTearDown(controller.dispose);
  final rig = _Rig(tester, controller);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: DismissiblePage(
          controller: wiring == _Wiring.pageController
              ? controller as DismissiblePageScrollController
              : null,
          direction: direction,
          gesture: gesture,
          transform:
              const DismissiblePageTransform(dragSensitivity: _dragSensitivity),
          onDismissed: () => rig.dismissed = true,
          onDragUpdate: rig.onDragUpdate,
          onWillDismiss: onWillDismiss,
          onDragStart: onDragStart,
          onDragEnd: onDragEnd,
          child: ScrollConfiguration(
            behavior: const MaterialScrollBehavior().copyWith(physics: physics),
            child: SingleChildScrollView(
              controller: controller,
              reverse: reverse,
              child: const SizedBox(width: 400, height: 4000),
            ),
          ),
        ),
      ),
    ),
  );
  return rig;
}

/// Records the velocity of every spring that is started.
class _SpyPhysics extends BouncingScrollPhysics {
  const _SpyPhysics(this.velocities, {super.parent});

  final List<double> velocities;

  @override
  _SpyPhysics applyTo(ScrollPhysics? ancestor) =>
      _SpyPhysics(velocities, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    velocities.add(velocity);
    return super.createBallisticSimulation(position, velocity);
  }
}

/// Scrolls away from the top and back past it, in one gesture that began at
/// the top. The last move crosses the edge, which is where bouncing physics
/// would overshoot.
Future<TestGesture> _overshootTop(_Rig rig) async {
  final gesture = await rig.tester.startGesture(_start);
  await rig.drag(gesture, -105);
  await rig.drag(gesture, 113, step: 13);
  return gesture;
}

/// Flings a bouncing list into its top edge and returns while it overscrolls.
Future<void> _bounceOffTop(_Rig rig) async {
  final tester = rig.tester;
  final scroll = await tester.startGesture(_start);
  await rig.drag(scroll, -400, step: 20);
  await scroll.up();
  await tester.pumpAndSettle();

  await tester.fling(
    find.byType(SingleChildScrollView),
    const Offset(0, 300),
    3000,
  );
  for (var i = 0; i < 40 && rig.offset >= -5; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(rig.offset, lessThan(-5), reason: 'the list must be mid-bounce');
}

/// The same as [_bounceOffTop] for the bottom edge.
Future<void> _bounceOffBottom(_Rig rig) async {
  final tester = rig.tester;
  final position = rig.controller.position;
  position.jumpTo(position.maxScrollExtent - 400);
  await tester.pump();
  await tester.fling(
    find.byType(SingleChildScrollView),
    const Offset(0, -300),
    3000,
  );
  for (var i = 0; i < 40 && rig.offset <= position.maxScrollExtent + 5; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(
    rig.offset,
    greaterThan(position.maxScrollExtent + 5),
    reason: 'the list must be mid-bounce',
  );
}

void main() {
  for (final physics in <String, ScrollPhysics>{
    'clamping': const ClampingScrollPhysics(),
    'bouncing': const BouncingScrollPhysics(),
  }.entries) {
    group('${physics.key} physics with the page controller', () {
      testWidgets('pulling the page and pushing back scrolls the content',
          (tester) async {
        final rig = await _pump(tester, physics.value);

        final gesture = await tester.startGesture(_start);
        await rig.drag(gesture, 100);
        expect(rig.dy, greaterThan(0));
        await rig.drag(gesture, -300);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(rig.dy, 0);
        expect(rig.minDy, 0, reason: 'the page must stop at its origin');
        expect(rig.offset, greaterThan(100));
        expect(rig.overscrollUnderPage, isNull);
        expect(rig.dismissed, isFalse);
      });

      testWidgets('a fast reversal hands the rest to the list', (tester) async {
        final rig = await _pump(tester, physics.value);

        final gesture = await tester.startGesture(_start);
        await rig.drag(gesture, 80, step: 40);
        await rig.drag(gesture, -400, step: 100);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(rig.dy, 0);
        expect(rig.minDy, 0);
        expect(rig.offset, greaterThan(100));
        expect(rig.dismissed, isFalse);
      });

      testWidgets('pushing up after crossing the top does not lift the page',
          (tester) async {
        final rig = await _pump(tester, physics.value);

        final gesture = await _overshootTop(rig);
        expect(rig.offset, 0, reason: 'the list stops at the edge');
        expect(rig.dy, greaterThan(0));

        await rig.drag(gesture, -300, step: 3);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(rig.dy, 0);
        expect(rig.minDy, 0, reason: 'the page must stop at its origin');
        expect(rig.offset, greaterThan(100));
        expect(rig.overscrollUnderPage, isNull);
        expect(rig.dismissed, isFalse);
      });

      testWidgets('pushing down after crossing the bottom keeps the page',
          (tester) async {
        final rig = await _pump(tester, physics.value);
        final max = rig.controller.position.maxScrollExtent;
        rig.controller.jumpTo(max);
        await tester.pump();

        final gesture = await tester.startGesture(_start);
        await rig.drag(gesture, 105);
        await rig.drag(gesture, -113, step: 13);
        expect(rig.offset, max, reason: 'the list stops at the edge');
        expect(rig.dy, lessThan(0));

        await rig.drag(gesture, 300, step: 3);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(rig.dy, 0);
        expect(rig.maxDy, 0, reason: 'the page must stop at its origin');
        expect(rig.offset, lessThan(max - 100));
        expect(rig.overscrollUnderPage, isNull);
        expect(rig.dismissed, isFalse);
      });

      testWidgets('a delta crossing the edge moves the page once',
          (tester) async {
        final rig = await _pump(tester, physics.value);

        final gesture = await tester.startGesture(_start);
        await rig.drag(gesture, -100);
        final toTop = rig.offset;
        expect(toTop, greaterThan(0));

        await rig.drag(gesture, toTop + 30, step: toTop + 30);
        expect(rig.offset, 0);
        expect(rig.dy, closeTo(30 * _dragSensitivity, 0.001));
        await gesture.up();
        await tester.pumpAndSettle();
      });

      testWidgets('carrying on past the top still dismisses', (tester) async {
        final rig = await _pump(tester, physics.value);

        final gesture = await _overshootTop(rig);
        await rig.drag(gesture, 400);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(rig.overscrollUnderPage, isNull);
        expect(rig.dismissed, isTrue);
      });
    });

    for (final wiring in [
      _Wiring.scrollableOnlyController,
      _Wiring.plainController,
    ]) {
      group('${physics.key} physics with ${wiring.name}', () {
        testWidgets('a pull still dismisses', (tester) async {
          final rig = await _pump(tester, physics.value, wiring: wiring);

          final gesture = await tester.startGesture(_start);
          await rig.drag(gesture, 600, step: 20);
          await gesture.up();
          await tester.pumpAndSettle();

          expect(rig.dismissed, isTrue);
        });

        testWidgets('pulling and pushing back stops the page at its origin',
            (tester) async {
          final rig = await _pump(tester, physics.value, wiring: wiring);

          final gesture = await tester.startGesture(_start);
          await rig.drag(gesture, 100);
          expect(rig.dy, greaterThan(0));
          await rig.drag(gesture, -300);
          await gesture.up();
          await tester.pumpAndSettle();

          expect(rig.dy, 0);
          expect(rig.minDy, 0, reason: 'the page must stop at its origin');
          expect(rig.offset, greaterThan(100));
          expect(rig.dismissed, isFalse);
        });

        testWidgets('pushing up after crossing the top does not lift the page',
            (tester) async {
          final rig = await _pump(tester, physics.value, wiring: wiring);

          final gesture = await _overshootTop(rig);
          await rig.drag(gesture, -300, step: 3);
          await gesture.up();
          await tester.pumpAndSettle();

          expect(rig.dy, 0);
          expect(rig.minDy, 0, reason: 'the page must stop at its origin');
          expect(rig.offset, greaterThan(100));
          expect(rig.dismissed, isFalse);
        });

        testWidgets('a reversed list stops the page at its origin',
            (tester) async {
          final rig = await _pump(
            tester,
            physics.value,
            wiring: wiring,
            reverse: true,
          );

          final gesture = await tester.startGesture(_start);
          await rig.drag(gesture, -100);
          expect(rig.dy, lessThan(0));
          await rig.drag(gesture, 300);
          await gesture.up();
          await tester.pumpAndSettle();

          expect(rig.dy, 0);
          expect(rig.maxDy, 0, reason: 'the page must stop at its origin');
          expect(rig.offset, greaterThan(100));
          expect(rig.dismissed, isFalse);
        });

        testWidgets('every drag start gets a drag end', (tester) async {
          var starts = 0;
          var ends = 0;
          final rig = await _pump(
            tester,
            physics.value,
            wiring: wiring,
            onDragStart: () => starts++,
            onDragEnd: () => ends++,
          );

          final first = await tester.startGesture(_start);
          await rig.drag(first, 60);
          await first.up();
          // Mid-rebound: the page is displaced but no longer dragging.
          await tester.pump(const Duration(milliseconds: 16));
          expect(rig.dy, greaterThan(0));

          final second = await tester.startGesture(_start);
          // The first move only wins the arena; the next one crosses the
          // origin in a single update.
          await second.moveBy(const Offset(0, -20));
          await rig.drag(second, -300, step: 300);
          await tester.pump(const Duration(milliseconds: 16));
          expect(rig.dy, 0, reason: 'the rebound must not resume');
          await second.up();
          await tester.pumpAndSettle();

          expect(rig.dy, 0);
          expect(rig.minDy, 0);
          expect(starts, greaterThan(0));
          expect(ends, starts);
        });

        testWidgets('a pending confirmation holds the page', (tester) async {
          final answer = Completer<bool>();
          final rig = await _pump(
            tester,
            physics.value,
            wiring: wiring,
            onWillDismiss: () => answer.future,
          );

          final pull = await tester.startGesture(_start);
          await rig.drag(pull, 600, step: 20);
          await pull.up();
          await tester.pump(const Duration(milliseconds: 500));
          final held = rig.dy;
          expect(held, greaterThan(0));

          final push = await tester.startGesture(_start);
          // The first move only wins the arena; the next one would cross the
          // origin in a single update.
          await push.moveBy(const Offset(0, -20));
          await rig.drag(push, -1500, step: 1500);
          await push.up();
          await tester.pump(const Duration(milliseconds: 16));
          expect(rig.dy, held, reason: 'the page waits for the answer');

          answer.complete(false);
          await tester.pumpAndSettle();
          expect(rig.dy, 0);
          expect(rig.dismissed, isFalse);
        });
      });
    }
  }

  for (final wiring in [
    _Wiring.scrollableOnlyController,
    _Wiring.plainController,
  ]) {
    testWidgets('re-grabbing a bounce with ${wiring.name} keeps the page down',
        (tester) async {
      final rig = await _pump(
        tester,
        const BouncingScrollPhysics(),
        wiring: wiring,
      );
      await _bounceOffTop(rig);

      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 60, step: 5);
      await rig.drag(gesture, -300, step: 3);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(rig.minDy, 0, reason: 'the page must not follow the finger up');
      expect(rig.offset, greaterThan(100));
      expect(rig.dismissed, isFalse);
    });
  }

  for (final wiring in [
    _Wiring.scrollableOnlyController,
    _Wiring.plainController,
  ]) {
    for (final (edge, bounce, sign) in [
      ('top', _bounceOffTop, 1.0),
      ('bottom', _bounceOffBottom, -1.0),
    ]) {
      testWidgets(
          'a pull during a bounce at the $edge with ${wiring.name} moves the '
          'page', (tester) async {
        final rig = await _pump(
          tester,
          const BouncingScrollPhysics(),
          wiring: wiring,
        );
        await bounce(rig);
        expect(rig.dy, 0);
        final gesture = await tester.startGesture(_start);
        await rig.drag(gesture, sign * 100);
        expect(rig.dy * sign, greaterThan(0));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(rig.dy, 0);
      });

      testWidgets(
          'a flick during a bounce at the $edge with ${wiring.name} does not '
          'dismiss by its speed', (tester) async {
        final rig = await _pump(
          tester,
          const BouncingScrollPhysics(),
          wiring: wiring,
          // The page moves less and slower than the finger here, as the list
          // resists.
          gesture: const DismissiblePageGesture(
            flingVelocity: 200,
            flingMinDistance: 0.02,
          ),
        );
        final list = find.byType(SingleChildScrollView);
        await bounce(rig);
        await tester.fling(list, Offset(0, sign * 140), 4000);
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pumpAndSettle();
        expect((sign > 0 ? rig.maxDy : -rig.minDy), greaterThan(12));
        expect(rig.dismissed, isFalse);

        await tester.fling(list, Offset(0, sign * 140), 4000);
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pumpAndSettle();
        expect(rig.dismissed, isTrue, reason: 'a settled list still flings');
      });
    }
  }

  for (final wiring in [
    _Wiring.scrollableOnlyController,
    _Wiring.plainController,
  ]) {
    testWidgets('a long pull during a bounce with ${wiring.name} dismisses',
        (tester) async {
      final rig = await _pump(
        tester,
        const BouncingScrollPhysics(),
        wiring: wiring,
      );
      await _bounceOffTop(rig);
      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 250);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rig.dismissed, isTrue);
    });
  }

  for (final wiring in _Wiring.values) {
    testWidgets(
        'a flick on a nearly settled list with ${wiring.name} dismisses',
        (tester) async {
      final rig = await _pump(
        tester,
        const BouncingScrollPhysics(),
        wiring: wiring,
        gesture: wiring == _Wiring.pageController
            ? const DismissiblePageGesture()
            : const DismissiblePageGesture(
                flingVelocity: 200,
                flingMinDistance: 0.02,
              ),
      );
      await _bounceOffTop(rig);
      for (var i = 0; i < 100 && rig.offset < -1.5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(rig.offset, inExclusiveRange(-2, 0));

      await tester.fling(
        find.byType(SingleChildScrollView),
        const Offset(0, 140),
        3000,
      );
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpAndSettle();
      expect(rig.dismissed, isTrue);
    });
  }

  testWidgets('the momentum of a bounce does not push the page',
      (tester) async {
    Future<double> reach({required bool bouncing}) async {
      await tester.pumpWidget(const SizedBox());
      final rig = await _pump(
        tester,
        const BouncingScrollPhysics(),
        gesture: const DismissiblePageGesture(flingVelocity: double.infinity),
      );
      if (bouncing) await _bounceOffTop(rig);
      await tester.fling(
        find.byType(SingleChildScrollView),
        const Offset(0, 100),
        3000,
      );
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      expect(rig.dismissed, isFalse);
      return rig.maxDy;
    }

    final settled = await reach(bouncing: false);
    expect(await reach(bouncing: true), closeTo(settled, 0.5));
  });

  group('a flick that the page did not follow', () {
    testWidgets('leaves the list alone while a confirmation is pending',
        (tester) async {
      final answer = Completer<bool>();
      final rig = await _pump(
        tester,
        const BouncingScrollPhysics(),
        onWillDismiss: () => answer.future,
      );
      final pull = await tester.startGesture(_start);
      await rig.drag(pull, 250);
      await pull.up();
      await tester.pump();
      final held = rig.dy;
      expect(held, greaterThan(0));

      for (final dy in [-240.0, 240.0]) {
        await tester.flingFrom(_start, Offset(0, dy), 3000);
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(rig.offset, 0);
        }
        expect(rig.dy, held);
      }

      answer.complete(false);
      await tester.pumpAndSettle();
      expect(rig.dy, 0);
      expect(rig.offset, 0);
    });

    testWidgets('leaves a second list alone while the first holds the page',
        (tester) async {
      final controller = DismissiblePageScrollController();
      addTearDown(controller.dispose);
      var dy = 0.0;
      Widget list() => Expanded(
            child: SingleChildScrollView(
              controller: controller,
              physics: const BouncingScrollPhysics(),
              child: const SizedBox(width: 400, height: 4000),
            ),
          );
      await tester.pumpWidget(
        MaterialApp(
          home: DismissiblePage(
            controller: controller,
            onDismissed: () {},
            onDragUpdate: (details) => dy = details.offset.dy,
            child: Row(children: [list(), list()]),
          ),
        ),
      );
      final hold = await tester.startGesture(const Offset(200, 200));
      for (var i = 0; i < 10; i++) {
        await hold.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final held = dy;
      expect(held, greaterThan(0));

      await tester.flingFrom(
        const Offset(600, 300),
        const Offset(0, -240),
        3000,
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(controller.positions.last.pixels, 0);
      expect(dy, held);
      await hold.up();
      await tester.pumpAndSettle();
      expect(dy, 0);
    });

    testWidgets('scrolls the list once the page is home again', (tester) async {
      final answer = Completer<bool>();
      final rig = await _pump(
        tester,
        const BouncingScrollPhysics(),
        onWillDismiss: () => answer.future,
      );
      final pull = await tester.startGesture(_start);
      await rig.drag(pull, 250);
      await pull.up();
      await tester.pump();

      var time = const Duration(seconds: 1);
      final push = await tester.createGesture();
      await push.down(_start, timeStamp: time);
      Future<void> move(int times) async {
        for (var i = 0; i < times; i++) {
          time += const Duration(milliseconds: 8);
          await push.moveBy(const Offset(0, -15), timeStamp: time);
          await tester.pump(const Duration(milliseconds: 8));
        }
      }

      await move(4);
      expect(rig.offset, 0);
      answer.complete(false);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(rig.dy, 0);
      time += const Duration(seconds: 2);
      await move(8);
      final scrolled = rig.offset;
      expect(scrolled, greaterThan(50));
      await push.up(timeStamp: time);
      await tester.pumpAndSettle();
      expect(rig.offset, greaterThan(scrolled + 100));
    });
  });

  group('grabbing a bouncing list', () {
    const physics = BouncingScrollPhysics();

    for (final (edge, bounce, sign) in [
      ('top', _bounceOffTop, 1.0),
      ('bottom', _bounceOffBottom, -1.0),
    ]) {
      double edgeOf(_Rig rig) =>
          sign > 0 ? 0 : rig.controller.position.maxScrollExtent;

      testWidgets('a pull away from the $edge dismisses', (tester) async {
        final rig = await _pump(tester, physics);
        await bounce(rig);
        expect(rig.dy, 0, reason: 'a bounce alone never moves the page');

        final gesture = await tester.startGesture(_start);
        await rig.drag(gesture, sign * 250);
        expect(rig.dy * sign, greaterThan(0));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(rig.dismissed, isTrue);
      });

      testWidgets('the $edge settles under a page that is held still',
          (tester) async {
        final rig = await _pump(tester, physics);
        await bounce(rig);

        final gesture = await tester.startGesture(_start);
        await rig.drag(gesture, sign * 60, step: 5);
        final held = rig.dy;
        expect(held * sign, greaterThan(0));

        var overscroll = (rig.offset - edgeOf(rig)).abs();
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final next = (rig.offset - edgeOf(rig)).abs();
          expect(next, lessThanOrEqualTo(overscroll));
          expect(overscroll - next, lessThan(20), reason: 'no visible jump');
          overscroll = next;
        }
        expect(rig.offset, edgeOf(rig));
        expect(rig.dy, held, reason: 'only the finger moves the page');

        await gesture.up();
        await tester.pumpAndSettle();
        expect(rig.dy, 0);
        expect(rig.offset, edgeOf(rig));
        expect(rig.dismissed, isFalse);
      });

      testWidgets('a release while the $edge settles lets both go back',
          (tester) async {
        final rig = await _pump(tester, physics);
        await bounce(rig);

        final gesture = await tester.startGesture(_start);
        await rig.drag(gesture, sign * 40, step: 20);
        expect(rig.controller.position.outOfRange, isTrue);
        expect(rig.dy * sign, greaterThan(0));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(rig.dy, 0);
        expect(rig.offset, edgeOf(rig));
        expect(rig.dismissed, isFalse);
      });

      testWidgets('a flick at the $edge does not dismiss by its speed',
          (tester) async {
        final rig = await _pump(tester, physics);
        final list = find.byType(SingleChildScrollView);
        await bounce(rig);

        await tester.fling(list, Offset(0, sign * 140), 3000);
        await tester.pumpAndSettle();
        expect((sign > 0 ? rig.maxDy : -rig.minDy), greaterThan(60));
        expect(rig.dismissed, isFalse);
        expect(rig.offset, edgeOf(rig));

        // The same flick on the settled list does.
        await tester.fling(list, Offset(0, sign * 140), 3000);
        await tester.pumpAndSettle();
        expect(rig.dismissed, isTrue);
      });
    }

    testWidgets('the page takes over without a jump', (tester) async {
      final rig = await _pump(tester, physics);
      await _bounceOffTop(rig);
      final grabbed = rig.offset;

      final gesture = await tester.startGesture(_start);
      // The first move wins the arena, and bouncing physics hold back the first
      // few pixels after it.
      await gesture.moveBy(const Offset(0, 30));
      await gesture.moveBy(const Offset(0, 10));
      final before = rig.dy;
      await gesture.moveBy(const Offset(0, 5));
      expect(rig.dy - before, closeTo(5 * _dragSensitivity, 0.001));
      expect(rig.offset, closeTo(grabbed, 0.001));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('pushing back at once stops the settling list', (tester) async {
      final rig = await _pump(tester, physics);
      await _bounceOffTop(rig);

      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 40, step: 20);
      expect(rig.controller.position.outOfRange, isTrue);
      await rig.drag(gesture, -240, step: 80);
      final scrolled = rig.offset;
      expect(scrolled, greaterThan(50));
      await tester.pump(const Duration(milliseconds: 300));
      expect(rig.offset, scrolled, reason: 'the finger holds the list');
      expect(rig.dy, 0);
      expect(rig.minDy, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rig.dismissed, isFalse);
    });

    testWidgets('pushing back exactly to the origin stops the settling list',
        (tester) async {
      final controller = DismissiblePageScrollController();
      addTearDown(controller.dispose);
      final rig = _Rig(tester, controller);
      await tester.pumpWidget(
        MaterialApp(
          home: DismissiblePage(
            controller: controller,
            transform: const DismissiblePageTransform(dragSensitivity: 1),
            onDismissed: () {},
            onDragUpdate: rig.onDragUpdate,
            child: SingleChildScrollView(
              controller: controller,
              physics: physics,
              child: const SizedBox(width: 400, height: 4000),
            ),
          ),
        ),
      );
      await _bounceOffTop(rig);

      final gesture = await tester.startGesture(_start);
      await gesture.moveBy(const Offset(0, 32)); // wins the arena
      await gesture.moveBy(const Offset(0, 32));
      await tester.pump(const Duration(milliseconds: 16));
      expect(rig.dy, greaterThan(0));
      await gesture.moveBy(Offset(0, -rig.dy));
      expect(rig.dy, 0);
      final held = rig.offset;
      expect(held, lessThan(0));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(rig.offset, held, reason: 'the finger holds the list');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rig.offset, 0);
    });

    testWidgets('a new size while the list settles keeps its speed',
        (tester) async {
      final velocities = <double>[];
      final controller = DismissiblePageScrollController();
      addTearDown(controller.dispose);
      final rig = _Rig(tester, controller);
      Widget app(double itemHeight) => MaterialApp(
            home: DismissiblePage(
              controller: controller,
              onDismissed: () {},
              onDragUpdate: rig.onDragUpdate,
              child: ListView.builder(
                controller: controller,
                physics: _SpyPhysics(velocities),
                itemCount: 60,
                itemExtent: itemHeight,
                itemBuilder: (_, __) => const SizedBox(),
              ),
            ),
          );
      await tester.pumpWidget(app(60));
      controller.jumpTo(300);
      await tester.pump();
      await tester.flingFrom(_start, const Offset(0, 200), 3000);
      for (var i = 0; i < 40 && rig.offset >= -20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 60, step: 20);
      expect(rig.offset, lessThan(-2));

      velocities.clear();
      await tester.pumpWidget(app(61));
      expect(velocities, [greaterThan(10)]);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rig.offset, 0);
      expect(rig.dy, 0);
    });

    testWidgets('jumpTo while the list settles wins', (tester) async {
      final rig = await _pump(tester, physics);
      await _bounceOffTop(rig);

      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 40, step: 20);
      rig.controller.jumpTo(500);
      await tester.pumpAndSettle();
      expect(rig.offset, 500);
      expect(rig.dy, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rig.dismissed, isFalse);
    });

    testWidgets('new physics while the list settles keep it settling',
        (tester) async {
      final controller = DismissiblePageScrollController();
      addTearDown(controller.dispose);
      final rig = _Rig(tester, controller);
      Widget app(ScrollPhysics physics) => MaterialApp(
            home: DismissiblePage(
              controller: controller,
              onDismissed: () => rig.dismissed = true,
              onDragUpdate: rig.onDragUpdate,
              child: SingleChildScrollView(
                controller: controller,
                physics: physics,
                child: const SizedBox(width: 400, height: 4000),
              ),
            ),
          );
      await tester.pumpWidget(app(physics));
      await _bounceOffTop(rig);

      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 40, step: 20);
      expect(controller.position.outOfRange, isTrue);
      final old = controller.position;
      await tester.pumpWidget(
        app(const AlwaysScrollableScrollPhysics(parent: physics)),
      );
      expect(controller.position, isNot(same(old)));
      final held = rig.dy;
      expect(held, greaterThan(0));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(rig.offset, 0);
      expect(rig.dy, held);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rig.dy, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a direction the page cannot take stays with the list',
        (tester) async {
      final rig = await _pump(
        tester,
        physics,
        direction: DismissiblePageDismissDirection.up,
      );
      await _bounceOffTop(rig);
      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 300);
      expect(rig.dy, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rig.dismissed, isFalse);
      expect(rig.offset, 0);
    });

    testWidgets('a pull outside the drag region stays with the list',
        (tester) async {
      final rig = await _pump(
        tester,
        physics,
        gesture: const DismissiblePageGesture(
          dragRegion: DismissiblePageDragRegion.edge(
            DismissiblePageSide.up,
            80,
          ),
        ),
      );
      await _bounceOffTop(rig);
      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 300);
      expect(rig.dy, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rig.dismissed, isFalse);
      expect(rig.offset, 0);
    });

    testWidgets('onWillDismiss can keep the page', (tester) async {
      var asked = 0;
      final rig = await _pump(
        tester,
        physics,
        onWillDismiss: () {
          asked++;
          return false;
        },
      );
      await _bounceOffTop(rig);
      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 250);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(asked, 1);
      expect(rig.dismissed, isFalse);
      expect(rig.dy, 0);
      expect(rig.offset, 0);
    });

    testWidgets('scrolling to the top and carrying on stays a scroll',
        (tester) async {
      final rig = await _pump(tester, physics);
      rig.controller.jumpTo(200);
      await tester.pump();
      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 500);
      expect(rig.offset, lessThan(0));
      expect(rig.dy, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(rig.dismissed, isFalse);
    });

    testWidgets('pull then push scrolls the content', (tester) async {
      final rig = await _pump(tester, physics);
      await _bounceOffTop(rig);

      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 60, step: 5);
      await rig.drag(gesture, -300, step: 3);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(rig.minDy, 0, reason: 'the page must not follow the finger up');
      expect(rig.offset, greaterThan(100));
      expect(rig.dismissed, isFalse);
    });

    testWidgets('a new pull once it settled dismisses', (tester) async {
      final rig = await _pump(tester, physics);
      await _bounceOffTop(rig);
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(_start);
      await rig.drag(gesture, 600, step: 20);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(rig.dismissed, isTrue);
    });
  });
}
