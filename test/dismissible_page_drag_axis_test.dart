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
}) async {
  final log = _PageLog();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: DismissiblePage.builder(
          direction: direction,
          onDismissed: () => log.dismissals++,
          onDragStart: () => log.starts++,
          onDragUpdate: (details) => log.offset = details.offset,
          builder: (context, controller) => content(controller),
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
        // The tap competes with the page, so the page has to claim the drag.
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
}
