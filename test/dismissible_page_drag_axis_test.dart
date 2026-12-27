import 'package:dismissible_page/dismissible_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

const _platforms = TargetPlatformVariant(
  <TargetPlatform>{TargetPlatform.android, TargetPlatform.iOS},
);

/// What a drag did to the page.
class _PageLog {
  int starts = 0;
  int dismissals = 0;
  Offset offset = Offset.zero;
}

Future<_PageLog> _pump(
  WidgetTester tester, {
  required DismissiblePageDismissDirection direction,
  required Widget Function(ScrollController controller) content,
  TextDirection textDirection = TextDirection.ltr,
}) async {
  final log = _PageLog();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Directionality(
          textDirection: textDirection,
          child: DismissiblePage.builder(
            direction: direction,
            onDismissed: () => log.dismissals++,
            onDragStart: () => log.starts++,
            onDragUpdate: (details) => log.offset = details.offset,
            builder: (context, controller) => content(controller),
          ),
        ),
      ),
    ),
  );
  return log;
}

/// Five moves across the list's axis, then [along] pixels along it.
Future<void> _dragAcrossThenAlong(
  WidgetTester tester, {
  required Axis axis,
  required double along,
}) async {
  Offset onAxis(double main, double cross) =>
      axis == Axis.vertical ? Offset(cross, main) : Offset(main, cross);

  final gesture = await tester.startGesture(const Offset(400, 300));
  Future<void> move(Offset delta) async {
    await gesture.moveBy(delta);
    await tester.pump(const Duration(milliseconds: 16));
  }

  for (var i = 0; i < 5; i++) {
    await move(onAxis(along.sign, 10));
  }
  for (var moved = 0.0; moved < along.abs(); moved += 10) {
    await move(onAxis(10 * along.sign, 0));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  const directions = <DismissiblePageDismissDirection, Axis>{
    DismissiblePageDismissDirection.vertical: Axis.vertical,
    DismissiblePageDismissDirection.down: Axis.vertical,
    DismissiblePageDismissDirection.up: Axis.vertical,
    DismissiblePageDismissDirection.horizontal: Axis.horizontal,
    DismissiblePageDismissDirection.startToEnd: Axis.horizontal,
    DismissiblePageDismissDirection.endToStart: Axis.horizontal,
  };

  for (final MapEntry(key: direction, value: axis) in directions.entries) {
    group('${direction.name}: a drag that starts across the list', () {
      late ScrollController list;

      Future<_PageLog> pumpList(WidgetTester tester) => _pump(
            tester,
            direction: direction,
            content: (controller) {
              list = controller;
              return ListView.builder(
                controller: controller,
                scrollDirection: axis,
                itemExtent: 100,
                itemCount: 50,
                itemBuilder: (context, index) => Text('Item $index'),
              );
            },
          );

      testWidgets(
        'scrolls back a list that is scrolled away',
        (tester) async {
          final log = await pumpList(tester);
          list.jumpTo(200);
          await tester.pump();

          await _dragAcrossThenAlong(tester, axis: axis, along: 150);

          expect(list.offset, lessThan(200));
          expect(log.starts, 0);
          expect(log.dismissals, 0);
        },
        variant: _platforms,
      );

      testWidgets(
        'scrolls a list that is at its start',
        (tester) async {
          final log = await pumpList(tester);

          await _dragAcrossThenAlong(tester, axis: axis, along: -150);

          expect(list.offset, greaterThan(0));
          expect(log.starts, 0);
          expect(log.dismissals, 0);
        },
        variant: _platforms,
      );
    });
  }

  testWidgets(
    'none: a drag that starts across the list scrolls it',
    (tester) async {
      late ScrollController list;
      await _pump(
        tester,
        direction: DismissiblePageDismissDirection.none,
        content: (controller) {
          list = controller;
          return ListView.builder(
            controller: controller,
            itemExtent: 100,
            itemCount: 50,
            itemBuilder: (context, index) => Text('Item $index'),
          );
        },
      );

      await _dragAcrossThenAlong(tester, axis: Axis.vertical, along: -150);

      expect(list.offset, greaterThan(0));
    },
    variant: _platforms,
  );

  testWidgets(
    'a page without a list still follows a drag that starts across',
    (tester) async {
      final log = await _pump(
        tester,
        direction: DismissiblePageDismissDirection.down,
        // The tap gives up once the finger moves, which leaves the page.
        content: (_) => GestureDetector(
          onTap: () {},
          child: const ColoredBox(color: Colors.blue, child: SizedBox.expand()),
        ),
      );

      await _dragAcrossThenAlong(tester, axis: Axis.vertical, along: 300);

      expect(log.starts, 1);
      expect(log.offset.dx, 0);
      expect(log.dismissals, 1);
    },
    variant: _platforms,
  );

  testWidgets(
    'a child that pans keeps a drag along the page axis',
    (tester) async {
      var panned = Offset.zero;
      final log = await _pump(
        tester,
        direction: DismissiblePageDismissDirection.down,
        content: (_) => GestureDetector(
          onPanUpdate: (details) => panned += details.delta,
          child: const ColoredBox(color: Colors.blue, child: SizedBox.expand()),
        ),
      );

      final gesture = await tester.startGesture(const Offset(400, 100));
      for (var i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, 10));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(panned.dy, greaterThan(0));
      expect(log.starts, 0);
    },
    variant: _platforms,
  );

  // A list across the page's axis stays in the arena for as long as the finger
  // does not move along it, so the page has to claim the drag.
  Future<(_PageLog, ScrollController)> pumpCrossList(
    WidgetTester tester,
    DismissiblePageDismissDirection direction,
    Axis listAxis, {
    TextDirection textDirection = TextDirection.ltr,
  }) async {
    late ScrollController list;
    final log = await _pump(
      tester,
      direction: direction,
      content: (controller) {
        list = controller;
        return ListView.builder(
          controller: controller,
          scrollDirection: listAxis,
          itemExtent: 100,
          itemCount: 50,
          itemBuilder: (context, index) => Text('Item $index'),
        );
      },
      textDirection: textDirection,
    );
    return (log, list);
  }

  Future<void> move(
    WidgetTester tester,
    TestGesture gesture,
    Offset step,
    int times,
  ) async {
    for (var i = 0; i < times; i++) {
      await gesture.moveBy(step);
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  // The outward drag of each one-way direction, and the list across its axis.
  const oneWay = <(DismissiblePageDismissDirection, TextDirection, Offset)>[
    (DismissiblePageDismissDirection.down, TextDirection.ltr, Offset(0, 10)),
    (DismissiblePageDismissDirection.up, TextDirection.ltr, Offset(0, -10)),
    (
      DismissiblePageDismissDirection.startToEnd,
      TextDirection.ltr,
      Offset(10, 0),
    ),
    (
      DismissiblePageDismissDirection.endToStart,
      TextDirection.ltr,
      Offset(-10, 0),
    ),
    (
      DismissiblePageDismissDirection.startToEnd,
      TextDirection.rtl,
      Offset(-10, 0),
    ),
    (
      DismissiblePageDismissDirection.endToStart,
      TextDirection.rtl,
      Offset(10, 0),
    ),
  ];

  for (final (direction, textDirection, outward) in oneWay) {
    final listAxis = outward.dx == 0 ? Axis.horizontal : Axis.vertical;
    // Scrolls the list forward. A horizontal list is reversed in RTL, but only
    // vertical lists are used there.
    final forward =
        listAxis == Axis.vertical ? const Offset(0, -10) : const Offset(-10, 0);

    group('${direction.name}, ${textDirection.name}, over a cross list:', () {
      testWidgets(
        'an outward drag moves the page',
        (tester) async {
          final (log, list) = await pumpCrossList(
            tester,
            direction,
            listAxis,
            textDirection: textDirection,
          );
          final gesture = await tester.startGesture(const Offset(400, 300));
          await move(tester, gesture, outward, 25);
          expect(log.starts, 1);
          expect(log.offset.distance, greaterThan(100));
          expect(list.offset, 0);
          await gesture.up();
          await tester.pumpAndSettle();
          expect(log.dismissals, 1);
        },
        variant: _platforms,
      );

      testWidgets(
        'a drag that starts the wrong way leaves the rest to the list',
        (tester) async {
          final (log, list) = await pumpCrossList(
            tester,
            direction,
            listAxis,
            textDirection: textDirection,
          );
          final gesture = await tester.startGesture(const Offset(400, 300));
          await move(tester, gesture, -outward, 5);
          await move(tester, gesture, forward, 15);
          expect(list.offset, greaterThan(100));
          expect(log.starts, 0);
          await gesture.up();
          await tester.pumpAndSettle();
        },
        variant: _platforms,
      );
    });
  }

  testWidgets(
    'a page that rebounds can be grabbed and pushed back',
    (tester) async {
      final (log, _) = await pumpCrossList(
        tester,
        DismissiblePageDismissDirection.down,
        Axis.horizontal,
      );
      final pull = await tester.startGesture(const Offset(400, 200));
      await move(tester, pull, const Offset(0, 10), 13);
      await pull.up();
      await tester.pump(const Duration(milliseconds: 16));
      expect(log.offset.dy, greaterThan(40));

      final push = await tester.startGesture(const Offset(400, 400));
      await move(tester, push, const Offset(0, -20), 2);
      expect(log.starts, 2);
      await push.up();
      await tester.pumpAndSettle();
      expect(log.offset, Offset.zero);
      expect(log.dismissals, 0);
    },
    variant: _platforms,
  );

  testWidgets(
    'movement does not add up over several drags',
    (tester) async {
      final (log, _) = await pumpCrossList(
        tester,
        DismissiblePageDismissDirection.down,
        Axis.horizontal,
      );
      for (var i = 0; i < 3; i++) {
        final gesture = await tester.startGesture(const Offset(400, 300));
        await move(tester, gesture, const Offset(0, 10), 3);
        await gesture.up();
        await tester.pumpAndSettle();
      }
      expect(log.starts, 0);
    },
    variant: _platforms,
  );
}
