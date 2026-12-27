import 'dart:async';

import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = Duration(milliseconds: 16);
const _platforms = TargetPlatformVariant(
  <TargetPlatform>{TargetPlatform.android, TargetPlatform.iOS},
);

/// Moves [gesture] by [step] once per frame, with matching timestamps.
Future<Duration> _move(
  WidgetTester tester,
  TestGesture gesture,
  Offset step,
  int frames, {
  Duration from = Duration.zero,
}) async {
  var time = from;
  for (var i = 0; i < frames; i++) {
    time += _frame;
    await gesture.moveBy(step, timeStamp: time);
    await tester.pump(_frame);
  }
  return time;
}

Widget _list(ScrollController? controller, {ScrollPhysics? physics}) =>
    ListView.builder(
      controller: controller,
      physics: physics,
      itemExtent: 100,
      itemCount: 50,
      itemBuilder: (_, index) => Text('Item $index'),
    );

/// What happened to the page.
class _Log {
  final List<String> events = [];
  Offset offset = Offset.zero;
  double furthest = 0;
}

Future<_Log> _pump(
  WidgetTester tester,
  Widget Function(DismissiblePageScrollController controller) content, {
  DismissiblePageDismissDirection direction =
      DismissiblePageDismissDirection.down,
  DismissiblePageGesture gesture = const DismissiblePageGesture(),
  DismissiblePageMotion motion = const DismissiblePageMotion(),
  FutureOr<bool> Function()? onWillDismiss,
}) async {
  final log = _Log();
  await tester.pumpWidget(
    MaterialApp(
      home: DismissiblePage.builder(
        direction: direction,
        gesture: gesture,
        motion: motion,
        onWillDismiss: onWillDismiss,
        onDragStart: () => log.events.add('start'),
        onDragEnd: () => log.events.add('end'),
        onDragCancel: () => log.events.add('cancel'),
        onDismissed: () => log.events.add('dismissed'),
        onDragUpdate: (details) {
          log.offset = details.offset;
          if (details.offset.dy > log.furthest) {
            log.furthest = details.offset.dy;
          }
        },
        builder: (_, controller) => content(controller),
      ),
    ),
  );
  return log;
}

/// A page over a list that can become too short to scroll.
class _ShrinkingPage extends StatefulWidget {
  const _ShrinkingPage({required this.onDragCancel});

  final VoidCallback onDragCancel;

  @override
  State<_ShrinkingPage> createState() => _ShrinkingPageState();
}

class _ShrinkingPageState extends State<_ShrinkingPage> {
  int _count = 50;

  void shrink() => setState(() => _count = 2);

  @override
  Widget build(BuildContext context) => DismissiblePage.builder(
        direction: DismissiblePageDismissDirection.down,
        onDragCancel: widget.onDragCancel,
        onDismissed: () {},
        builder: (_, controller) => ListView.builder(
          controller: controller,
          physics: const ClampingScrollPhysics(),
          itemExtent: 100,
          itemCount: _count,
          itemBuilder: (_, index) => Text('Item $index'),
        ),
      );
}

void main() {
  group('another scrollable does not release a held page:', () {
    for (final wait in [64, 200, 300]) {
      testWidgets(
        'a gallery pulled $wait ms after a swipe',
        (tester) async {
          final log = await _pump(
            tester,
            (_) => PageView(
              children: [for (var i = 0; i < 4; i++) Text('Photo $i')],
            ),
          );
          final swipe = await tester.startGesture(const Offset(600, 200));
          final time = await _move(tester, swipe, const Offset(-25, 0), 10);
          await swipe.up(timeStamp: time);
          await tester.pump();
          await tester.pump(Duration(milliseconds: wait));

          final pull = await tester.startGesture(const Offset(400, 150));
          await _move(tester, pull, const Offset(0, 8), 35);
          expect(log.events, ['start']);

          await pull.up();
          await tester.pumpAndSettle();
          expect(log.events, ['start', 'end', 'dismissed']);
        },
        variant: _platforms,
      );
    }

    // The finger starts on the area below the carousel.
    for (final (name, below) in [
      ('no list', (ScrollController _) => const SizedBox.expand()),
      ('the page list', _list),
      ('a plain list', (ScrollController _) => _list(ScrollController())),
    ]) {
      testWidgets(
        'a carousel that advances by itself, over $name',
        (tester) async {
          final carousel = PageController();
          addTearDown(carousel.dispose);
          final log = await _pump(
            tester,
            (controller) => Column(
              children: [
                SizedBox(
                  height: 150,
                  child: PageView(
                    controller: carousel,
                    children: const [Text('a'), Text('b'), Text('c')],
                  ),
                ),
                Expanded(child: below(controller)),
              ],
            ),
          );
          final pull = await tester.startGesture(const Offset(400, 200));
          var time = await _move(tester, pull, const Offset(0, 10), 15);
          // Leaves the carousel away from both of its edges, which must not
          // disarm the list under the finger.
          unawaited(
            carousel.nextPage(
              duration: const Duration(milliseconds: 100),
              curve: Curves.ease,
            ),
          );
          time = await _move(tester, pull, Offset.zero, 10, from: time);
          final held = log.offset.dy;
          expect(held, greaterThan(0));
          expect(log.events, ['start']);

          time = await _move(tester, pull, const Offset(0, 10), 10, from: time);
          expect(log.offset.dy, greaterThan(held + 15));
          expect(log.events, ['start']);

          // Whether that is far enough to dismiss depends on the friction of the
          // list.
          await pull.up(timeStamp: time);
          await tester.pumpAndSettle();
          expect(log.events.take(2), ['start', 'end']);
        },
        variant: _platforms,
      );
    }
  });

  group('code that scrolls the list under the finger sends the page back:', () {
    for (final own in [true, false]) {
      for (final animate in [true, false]) {
        testWidgets(
          '${animate ? 'animateTo' : 'jumpTo'}, page controller: $own',
          (tester) async {
            late ScrollController list;
            final log = await _pump(tester, (controller) {
              list = own ? controller : ScrollController();
              return _list(list, physics: const ClampingScrollPhysics());
            });
            final pull = await tester.startGesture(const Offset(400, 100));
            await _move(tester, pull, const Offset(0, 10), 30);
            if (animate) {
              unawaited(
                list.animateTo(
                  400,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.ease,
                ),
              );
            } else {
              list.jumpTo(400);
            }
            await tester.pumpAndSettle();
            await pull.up();
            await tester.pumpAndSettle();

            expect(log.events, ['start', 'cancel']);
            expect(log.offset, Offset.zero);
            expect(list.offset, 400);
          },
          variant: _platforms,
        );
      }
    }
  });

  group('a page is dismissed only once:', () {
    Future<GlobalKey<NavigatorState>> pumpRoutes(
      WidgetTester tester, {
      required bool list,
    }) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navigator, home: const Text('Home')),
      );
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const Text('Album')),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(
        navigator.currentState!.push(
          TransparentRoute<void>(
            builder: (context) => DismissiblePage.builder(
              onDismissed: () => Navigator.of(context).pop(),
              builder: (_, controller) => Stack(
                children: [
                  if (list) _list(controller) else const SizedBox.expand(),
                  const Text('Photo'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return navigator;
    }

    for (final list in [true, false]) {
      testWidgets(
        'when the app pops it during a drag, list: $list',
        (tester) async {
          final navigator = await pumpRoutes(tester, list: list);
          final pull = await tester.startGesture(const Offset(400, 100));
          await _move(tester, pull, const Offset(0, 10), 30);
          navigator.currentState!.pop();
          await tester.pumpAndSettle();

          expect(find.text('Photo'), findsNothing);
          expect(find.text('Album'), findsOneWidget);
        },
        variant: _platforms,
      );

      testWidgets(
        'and a dialog opened during a drag stays, list: $list',
        (tester) async {
          final navigator = await pumpRoutes(tester, list: list);
          final pull = await tester.startGesture(const Offset(400, 100));
          await _move(tester, pull, const Offset(0, 10), 30);
          unawaited(
            showDialog<void>(
              context: navigator.currentContext!,
              builder: (_) => const Text('Alert'),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Alert'), findsOneWidget);
          expect(find.text('Photo'), findsOneWidget);
        },
        variant: _platforms,
      );

      testWidgets(
        'when dismiss() is called during a drag, list: $list',
        (tester) async {
          var questions = 0;
          final log = await _pump(
            tester,
            (controller) => Stack(
              children: [
                if (list) _list(controller) else const SizedBox.expand(),
                const Text('Photo'),
              ],
            ),
            onWillDismiss: () {
              questions++;
              return true;
            },
          );
          final pull = await tester.startGesture(const Offset(400, 100));
          final time = await _move(tester, pull, const Offset(0, 10), 30);
          DismissiblePage.dismiss(tester.element(find.text('Photo')));
          // Still moving while the page leaves, and after it has left.
          await _move(tester, pull, const Offset(0, 5), 40, from: time);
          await pull.up();
          await tester.pumpAndSettle();

          expect(log.events, ['start', 'cancel', 'dismissed']);
          expect(questions, 1);
          expect(log.offset.dy, 600);
        },
        variant: _platforms,
      );
    }

    testWidgets('but a page that was kept can be dragged again',
        (tester) async {
      final log = await _pump(tester, (_) => const Text('Photo'));
      DismissiblePage.dismiss(tester.element(find.text('Photo')));
      await tester.pumpAndSettle();
      expect(log.offset.dy, 600);

      final drag = await tester.startGesture(const Offset(400, 550));
      await _move(tester, drag, const Offset(0, -50), 10);
      expect(log.offset.dy, lessThan(600));
      await drag.up();
      await tester.pumpAndSettle();
    });
  });

  for (final own in [true, false]) {
    testWidgets(
      'a second finger does not drop a pulled page, page controller: $own',
      (tester) async {
        final log = await _pump(
          tester,
          (controller) => _list(
            own ? controller : ScrollController(),
            physics: const ClampingScrollPhysics(),
          ),
        );
        final first = await tester.startGesture(const Offset(400, 100));
        await _move(tester, first, const Offset(0, 10), 30);
        final pulled = log.offset;
        expect(pulled.dy, greaterThan(108));

        final second =
            await tester.startGesture(const Offset(600, 500), pointer: 9);
        await tester.pump(const Duration(milliseconds: 80));
        await second.up();
        await tester.pump(const Duration(milliseconds: 500));
        expect(log.offset, pulled);

        await first.up();
        await tester.pumpAndSettle();
        expect(log.events, ['start', 'end', 'dismissed']);
      },
      variant: _platforms,
    );
  }

  group('a drag region over a list is judged where the finger went down:', () {
    for (final own in [true, false]) {
      // The list only recognizes the drag past its slop, outside the region.
      for (final (from, dismisses) in [
        (4.0, true),
        (35.0, true),
        (45.0, false),
      ]) {
        testWidgets(
          'at $from of 40, page controller: $own',
          (tester) async {
            final log = await _pump(
              tester,
              (controller) => _list(
                own ? controller : ScrollController(),
                physics: const ClampingScrollPhysics(),
              ),
              gesture: const DismissiblePageGesture(
                dragRegion: DismissiblePageDragRegion.edge(
                  DismissiblePageSide.up,
                  40,
                ),
              ),
            );
            final pull = await tester.startGesture(Offset(400, from));
            await _move(tester, pull, const Offset(0, 8), 40);
            await pull.up();
            await tester.pumpAndSettle();
            expect(log.events.contains('dismissed'), dismisses);
          },
          variant: _platforms,
        );
      }
    }
  });

  for (final list in [true, false]) {
    testWidgets(
      'a fling is measured in page pixels, list: $list',
      (tester) async {
        final log = await _pump(
          tester,
          (controller) => list ? _list(controller) : const SizedBox.expand(),
        );
        // 1187 finger pixels per second move the page at 831, which is below
        // the default flingVelocity of 1000.
        final slow = await tester.startGesture(const Offset(400, 100));
        final time = await _move(tester, slow, const Offset(0, 19), 7);
        await slow.up(timeStamp: time);
        await tester.pumpAndSettle();
        expect(log.events, ['start', 'end']);

        // 1625 finger pixels per second move it at 1137.
        final fast = await tester.startGesture(const Offset(400, 100));
        final end = await _move(tester, fast, const Offset(0, 26), 6);
        await fast.up(timeStamp: end);
        await tester.pumpAndSettle();
        expect(log.events.last, 'dismissed');
      },
      variant: _platforms,
    );
  }

  for (final step in [30.0, 60.0]) {
    testWidgets(
      'a fling of $step per frame that hits the top does not move the page',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        final log = await _pump(tester, (_) => _list(controller));
        final finger = await tester.startGesture(const Offset(400, 550));
        var time = await _move(tester, finger, const Offset(0, -25), 20);
        time = await _move(tester, finger, Offset(0, step), 4, from: time);
        expect(controller.offset, greaterThan(0));
        await finger.up(timeStamp: time);
        await tester.pumpAndSettle();

        expect(controller.offset, 0);
        expect(log.furthest, 0);
        expect(log.events, isEmpty);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }

  testWidgets(
    'a controller keeps working when another page takes it over',
    (tester) async {
      final controller = DismissiblePageScrollController();
      addTearDown(controller.dispose);
      var dismissed = 0;
      Widget page(int id) => MaterialApp(
            home: DismissiblePage(
              key: ValueKey(id),
              controller: controller,
              onDismissed: () => dismissed++,
              child: _list(controller),
            ),
          );
      await tester.pumpWidget(page(1));
      await tester.pumpWidget(page(2));
      final pull = await tester.startGesture(const Offset(400, 100));
      await _move(tester, pull, const Offset(0, 10), 30);
      await pull.up();
      await tester.pumpAndSettle();
      expect(dismissed, 1);
    },
    variant: _platforms,
  );

  for (final own in [true, false]) {
    testWidgets(
      'a list keeps the page after the background has faded out, '
      'page controller: $own',
      (tester) async {
        final external = ScrollController();
        addTearDown(external.dispose);
        final log = await _pump(
          tester,
          (controller) => _list(
            own ? controller : external,
            physics: const ClampingScrollPhysics(),
          ),
        );
        final pull = await tester.startGesture(const Offset(400, 100));
        // The background is gone from 0.4 of a page 600 pixels high.
        while (log.offset.dy <= 240) {
          await pull.moveBy(const Offset(0, 10));
          await tester.pump(_frame);
        }
        final held = log.offset;
        await tester.pumpAndSettle();
        expect(log.offset, held);
        expect(log.events, ['start']);

        await pull.up();
        await tester.pumpAndSettle();
        expect(log.events, ['start', 'end', 'dismissed']);
      },
      variant: _platforms,
    );
  }

  group('a second finger outside the list does not affect a held page:', () {
    const headerKey = Key('header');

    // A header that nothing but the page listens to, above a list.
    Future<_Log> pumpHeader(
      WidgetTester tester, {
      required bool own,
      Widget Function(Widget list)? wrapList,
    }) {
      final external = ScrollController();
      addTearDown(external.dispose);
      return _pump(tester, (controller) {
        final list = _list(own ? controller : external);
        return Column(
          children: [
            const SizedBox(
              key: headerKey,
              height: 100,
              width: double.infinity,
              child: ColoredBox(color: Colors.red),
            ),
            Expanded(child: wrapList?.call(list) ?? list),
          ],
        );
      });
    }

    for (final own in [true, false]) {
      for (final (name, frames, released) in [
        ('past the threshold', 55, ['start', 'end', 'dismissed']),
        ('before the threshold', 12, ['start', 'end']),
      ]) {
        for (final jitter in [Offset.zero, const Offset(0, 3)]) {
          testWidgets(
            'a tap on the header, $name, moving $jitter, '
            'page controller: $own',
            (tester) async {
              final log = await pumpHeader(tester, own: own);
              final first = await tester.startGesture(const Offset(400, 200));
              final time =
                  await _move(tester, first, const Offset(0, 10), frames);
              final held = log.offset;
              expect(held.dy, greaterThan(0));
              // The threshold is 0.18 of a page 600 pixels high.
              expect(held.dy > 108, released.contains('dismissed'));

              final second = await tester.startGesture(
                tester.getCenter(find.byKey(headerKey)),
                pointer: 9,
              );
              await _move(tester, second, jitter, 3);
              await second.up();
              await tester.pumpAndSettle();
              expect(log.events, ['start']);
              expect(log.offset, held);

              // The first finger still moves the page, and releases it.
              await _move(tester, first, const Offset(0, 1), 5, from: time);
              expect(log.offset.dy, greaterThan(held.dy));
              await first.up();
              await tester.pumpAndSettle();
              expect(log.events, released);
            },
            variant: _platforms,
          );
        }
      }

      testWidgets(
        'one that is cancelled, page controller: $own',
        (tester) async {
          final log = await pumpHeader(tester, own: own);
          final first = await tester.startGesture(const Offset(400, 200));
          await _move(tester, first, const Offset(0, 10), 30);
          final held = log.offset;

          for (final (pointer, at) in [
            (9, tester.getCenter(find.byKey(headerKey))),
            (10, const Offset(600, 550)),
          ]) {
            final second = await tester.startGesture(at, pointer: pointer);
            await tester.pump(_frame);
            await second.cancel();
            await tester.pumpAndSettle();
            expect(log.events, ['start']);
            expect(log.offset, held);
          }

          await first.cancel();
          await tester.pumpAndSettle();
          expect(log.events, ['start', 'cancel']);
          expect(log.offset, Offset.zero);
        },
        variant: _platforms,
      );

      testWidgets(
        'one on the list while the header is held, page controller: $own',
        (tester) async {
          final log = await pumpHeader(tester, own: own);
          final first = await tester.startGesture(const Offset(400, 50));
          await _move(tester, first, const Offset(0, 10), 30);
          final held = log.offset;

          // The pan that holds the page also takes this finger, so both move it.
          final second =
              await tester.startGesture(const Offset(400, 450), pointer: 9);
          await _move(tester, second, const Offset(0, 5), 10);
          await second.up();
          await tester.pumpAndSettle();
          expect(log.events, ['start']);
          expect(log.offset.dy, greaterThan(held.dy));

          await first.up();
          await tester.pumpAndSettle();
          expect(log.events, ['start', 'end', 'dismissed']);
        },
        variant: _platforms,
      );

      for (final cancelled in [true, false]) {
        testWidgets(
          'until the first one is ${cancelled ? 'cancelled' : 'lifted'}, '
          'then it takes over, page controller: $own',
          (tester) async {
            final log = await pumpHeader(tester, own: own);
            final first = await tester.startGesture(const Offset(400, 200));
            await _move(tester, first, const Offset(0, 10), 55);
            final held = log.offset;
            expect(held.dy, greaterThan(108));

            final second = await tester.startGesture(
              tester.getCenter(find.byKey(headerKey)),
            );
            final time = await _move(tester, second, const Offset(0, 5), 10);
            expect(log.offset, held);
            await (cancelled ? first.cancel() : first.up());
            await tester.pumpAndSettle();
            expect(log.events, ['start']);
            expect(log.offset, held);

            await _move(tester, second, const Offset(0, 5), 5, from: time);
            expect(log.offset.dy, greaterThan(held.dy));
            await second.up();
            await tester.pumpAndSettle();
            expect(log.events, ['start', 'end', 'dismissed']);
          },
          variant: _platforms,
        );
      }

      testWidgets(
        'and two lists hand it over, page controller: $own',
        (tester) async {
          final externals = [ScrollController(), ScrollController()];
          for (final external in externals) {
            addTearDown(external.dispose);
          }
          final log = await _pump(
            tester,
            (controller) => Row(
              children: [
                for (final external in externals)
                  Expanded(
                    child: _list(
                      own ? controller : external,
                      physics: const ClampingScrollPhysics(),
                    ),
                  ),
              ],
            ),
          );
          final first = await tester.startGesture(const Offset(200, 100));
          await _move(tester, first, const Offset(0, 10), 30);
          final held = log.offset;
          expect(held.dy, greaterThan(108));

          final second = await tester.startGesture(const Offset(600, 400));
          final time = await _move(tester, second, const Offset(0, 5), 10);
          await first.up();
          await tester.pumpAndSettle();
          expect(log.events, ['start']);
          expect(log.offset, held);

          await _move(tester, second, const Offset(0, 5), 5, from: time);
          expect(log.offset.dy, greaterThan(held.dy));
          await second.up();
          await tester.pumpAndSettle();
          expect(log.events, ['start', 'end', 'dismissed']);
        },
        variant: _platforms,
      );

      testWidgets(
        'and a page whose list was removed can be dragged again, '
        'page controller: $own',
        (tester) async {
          final removed = ValueNotifier(false);
          addTearDown(removed.dispose);
          final log = await pumpHeader(
            tester,
            own: own,
            wrapList: (list) => ValueListenableBuilder(
              valueListenable: removed,
              builder: (_, isRemoved, __) =>
                  isRemoved ? const SizedBox.expand() : list,
            ),
          );
          final first = await tester.startGesture(const Offset(400, 200));
          await _move(tester, first, const Offset(0, 10), 30);
          removed.value = true;
          await tester.pump();
          await first.up();
          await tester.pumpAndSettle();

          final again = await tester.startGesture(
            tester.getCenter(find.byKey(headerKey)),
          );
          await tester.pumpAndSettle();
          expect(log.offset, Offset.zero);
          await _move(tester, again, const Offset(0, 10), 30);
          await again.up();
          await tester.pumpAndSettle();
          expect(log.events.last, 'dismissed');
        },
        variant: _platforms,
      );
    }
  });

  group('a list that changes while it drags the page:', () {
    // Pulls the page past its threshold, then changes the content.
    Future<(TestGesture, _Log, double)> pullAndChange(
      WidgetTester tester,
      Widget Function(ScrollController controller, bool changed) content, {
      required bool own,
    }) async {
      final external = ScrollController();
      addTearDown(external.dispose);
      final changed = ValueNotifier(false);
      addTearDown(changed.dispose);
      final log = await _pump(
        tester,
        (controller) => ValueListenableBuilder(
          valueListenable: changed,
          builder: (_, value, __) =>
              content(own ? controller : external, value),
        ),
      );
      final pull = await tester.startGesture(const Offset(400, 100));
      await _move(tester, pull, const Offset(0, 10), 30);
      final held = log.offset.dy;
      expect(held, greaterThan(108));
      changed.value = true;
      await tester.pumpAndSettle();
      return (pull, log, held);
    }

    for (final own in [true, false]) {
      testWidgets('too short to scroll, page controller: $own', (tester) async {
        final (pull, log, _) = await pullAndChange(
          tester,
          own: own,
          // Without the overscroll indicator: Flutter 3.27's own one throws when
          // a list drops its drag during layout, also without this package.
          (controller, changed) => ScrollConfiguration(
            behavior: const ScrollBehavior().copyWith(overscroll: false),
            child: ListView.builder(
              controller: controller,
              primary: false,
              physics: const ClampingScrollPhysics(),
              itemExtent: 100,
              itemCount: changed ? 2 : 50,
              itemBuilder: (_, index) => Text('Item $index'),
            ),
          ),
        );
        expect(log.offset, Offset.zero);
        await pull.up();
        await tester.pumpAndSettle();
        expect(log.events, ['start', 'cancel']);
      });

      testWidgets('other physics, page controller: $own', (tester) async {
        final (pull, log, held) = await pullAndChange(
          tester,
          own: own,
          (controller, changed) => _list(
            controller,
            physics: changed
                ? const BouncingScrollPhysics()
                : const ClampingScrollPhysics(),
          ),
        );
        expect(log.offset.dy, held);
        await _move(
          tester,
          pull,
          const Offset(0, 5),
          5,
          from: const Duration(seconds: 1),
        );
        expect(log.offset.dy, greaterThan(held));
        await pull.up();
        await tester.pumpAndSettle();
        expect(log.events, ['start', 'end', 'dismissed']);
      });

      testWidgets('removed, page controller: $own', (tester) async {
        final (pull, log, _) = await pullAndChange(
          tester,
          own: own,
          (controller, changed) => changed
              ? const SizedBox.expand()
              : _list(controller, physics: const ClampingScrollPhysics()),
        );
        await pull.up();
        await tester.pumpAndSettle();
        expect(log.offset, Offset.zero);
        expect(log.events, ['start', 'cancel']);
      });
    }

    testWidgets('and onDragCancel may call setState', (tester) async {
      var cancelled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (_, setState) => Column(
              children: [
                Text('Cancelled: $cancelled'),
                Expanded(
                  child: _ShrinkingPage(
                    onDragCancel: () => setState(() => cancelled = true),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final pull = await tester.startGesture(const Offset(400, 200));
      await _move(tester, pull, const Offset(0, 10), 30);
      tester.state<_ShrinkingPageState>(find.byType(_ShrinkingPage)).shrink();
      await tester.pumpAndSettle();
      expect(find.text('Cancelled: true'), findsOneWidget);
      await pull.up();
      await tester.pumpAndSettle();
    });
  });

  testWidgets('a custom background without a color keeps the page',
      (tester) async {
    final events = <String>[];
    var offset = Offset.zero;
    await tester.pumpWidget(
      MaterialApp(
        home: DismissiblePage.builder(
          direction: DismissiblePageDismissDirection.down,
          background: DismissiblePageBackground.custom(
            (progress) => progress < 0.5 ? const Color(0xff000000) : null,
          ),
          onDragStart: () => events.add('start'),
          onDragCancel: () => events.add('cancel'),
          onDragUpdate: (details) => offset = details.offset,
          onDismissed: () => events.add('dismissed'),
          builder: (_, controller) =>
              _list(controller, physics: const ClampingScrollPhysics()),
        ),
      ),
    );
    final pull = await tester.startGesture(const Offset(400, 100));
    // Stop on the first frame without a color, at half of 0.4 of the page.
    while (offset.dy < 120) {
      await pull.moveBy(const Offset(0, 10));
      await tester.pump(_frame);
    }
    final held = offset;
    await tester.pumpAndSettle();
    expect(offset, held);
    expect(events, ['start']);
    await pull.up();
    await tester.pumpAndSettle();
    expect(events, ['start', 'dismissed']);
  });

  testWidgets('a touch right after a release does not undo the dismissal',
      (tester) async {
    final external = ScrollController();
    addTearDown(external.dispose);
    final log = await _pump(
      tester,
      (_) => Column(
        children: [
          const SizedBox(height: 100, child: Center(child: Text('Header'))),
          Expanded(
            child: _list(external, physics: const BouncingScrollPhysics()),
          ),
        ],
      ),
    );
    final pull = await tester.startGesture(const Offset(400, 200));
    await _move(tester, pull, const Offset(0, 10), 55);
    expect(log.offset.dy, greaterThan(108));
    await pull.up();
    // No frame in between, so the list has not reported the release yet.
    expect(log.events, ['start']);
    final again =
        await tester.startGesture(tester.getCenter(find.text('Header')));
    await tester.pump(_frame);
    expect(log.events, ['start', 'end', 'dismissed']);
    await again.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a background that has faded out lets touches through',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
              ),
            ),
            DismissiblePage(
              direction: DismissiblePageDismissDirection.down,
              hitTestBehavior: HitTestBehavior.deferToChild,
              onDismissed: () {},
              child: const Center(child: Text('Photo')),
            ),
          ],
        ),
      ),
    );
    await tester.tapAt(const Offset(50, 50));
    expect(taps, 0);

    DismissiblePage.dismiss(tester.element(find.text('Photo')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(50, 50));
    expect(taps, 1);
  });

  testWidgets('threshold haptics are light', (tester) async {
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _pump(
      tester,
      (_) => const SizedBox.expand(),
      motion: const DismissiblePageMotion(thresholdHaptics: true),
    );
    final pull = await tester.startGesture(const Offset(400, 100));
    await _move(tester, pull, const Offset(0, 10), 30);
    expect(haptics, ['HapticFeedbackType.lightImpact']);
    await pull.up();
    await tester.pumpAndSettle();
  });
}
