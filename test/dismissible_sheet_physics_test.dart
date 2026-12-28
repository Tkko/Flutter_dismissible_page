// A sheet and its list share a drag in the same way with any scroll physics.
import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _frame = Duration(milliseconds: 16);

const _physics = <String, ScrollPhysics?>{
  'default': null,
  'bouncing': BouncingScrollPhysics(),
  'fast bouncing': BouncingScrollPhysics(
    decelerationRate: ScrollDecelerationRate.fast,
  ),
  'clamping': ClampingScrollPhysics(),
  'always, bouncing': AlwaysScrollableScrollPhysics(
    parent: BouncingScrollPhysics(),
  ),
  'always, clamping': AlwaysScrollableScrollPhysics(
    parent: ClampingScrollPhysics(),
  ),
  'range maintaining': RangeMaintainingScrollPhysics(),
};

late ScrollController _list;

Future<void> _open(
  WidgetTester tester,
  ScrollPhysics? physics, {
  int count = 40,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Text('Home'))),
  );
  tester.element(find.text('Home')).showDismissibleSheet<void>(
    builder: (_, controller) {
      _list = controller;
      return Material(
        key: _sheet,
        child: ListView.builder(
          controller: controller,
          physics: physics,
          shrinkWrap: true,
          itemExtent: 50,
          itemCount: count,
          itemBuilder: (_, i) => Text('Item $i'),
        ),
      );
    },
  );
  await tester.pumpAndSettle();
}

double _top(WidgetTester tester) => tester.getTopLeft(find.byKey(_sheet)).dy;

Future<void> _move(WidgetTester tester, TestGesture finger, double dy) async {
  for (var i = 0; i < 10; i++) {
    await finger.moveBy(Offset(0, dy / 10));
    await tester.pump(_frame);
  }
}

void main() {
  for (final MapEntry(key: name, value: physics) in _physics.entries) {
    group('$name physics:', () {
      final both = TargetPlatformVariant.mobile();

      testWidgets(
        'a pull at the top moves the sheet, not the list',
        (tester) async {
          await _open(tester, physics);
          final rest = _top(tester);
          final finger = await tester.startGesture(const Offset(200, 400));
          await _move(tester, finger, 40);
          final from = _top(tester);
          await _move(tester, finger, 100);
          expect(_top(tester) - from, moreOrLessEquals(100, epsilon: 0.5));
          expect(_list.offset, moreOrLessEquals(0, epsilon: 0.5));

          // Back up in the same drag: the sheet first, then the list.
          await _move(tester, finger, rest - _top(tester) - 60);
          expect(_top(tester), moreOrLessEquals(rest, epsilon: 0.5));
          expect(_list.offset, moreOrLessEquals(60, epsilon: 1));
          await finger.up();
          await tester.pumpAndSettle();
          expect(_top(tester), moreOrLessEquals(rest, epsilon: 0.5));
        },
        variant: both,
      );

      testWidgets(
        'a pull from a scrolled list is only for the list',
        (tester) async {
          await _open(tester, physics);
          final rest = _top(tester);
          _list.jumpTo(100);
          await tester.pump();
          final finger = await tester.startGesture(const Offset(200, 300));
          await _move(tester, finger, 80);
          await _move(tester, finger, 200);
          expect(_top(tester), rest);
          expect(_list.offset, lessThanOrEqualTo(0));
          await finger.up();
          await tester.pumpAndSettle();
          expect(_top(tester), rest);
          expect(_list.offset, moreOrLessEquals(0, epsilon: 0.5));

          // The next one moves the sheet.
          final next = await tester.startGesture(const Offset(200, 300));
          await _move(tester, next, 200);
          expect(_top(tester), greaterThan(rest + 150));
          await next.cancel();
          await tester.pumpAndSettle();
        },
        variant: both,
      );

      testWidgets(
        'a flick that brings the list to its top keeps the sheet',
        (tester) async {
          await _open(tester, physics);
          final rest = _top(tester);
          _list.jumpTo(300);
          await tester.pump();
          await tester.fling(
            find.byKey(_sheet),
            const Offset(0, 150),
            3000,
          );
          var lowest = rest;
          while (tester.binding.hasScheduledFrame) {
            await tester.pump(_frame);
            if (_top(tester) > lowest) lowest = _top(tester);
          }
          expect(lowest, moreOrLessEquals(rest, epsilon: 0.5));
          expect(_list.offset, moreOrLessEquals(0, epsilon: 0.5));
        },
        variant: both,
      );

      testWidgets(
        'a flick down at the top closes it',
        (tester) async {
          await _open(tester, physics);
          await tester.fling(find.byKey(_sheet), const Offset(0, 150), 2000);
          await tester.pumpAndSettle();
          expect(find.byKey(_sheet), findsNothing);
        },
        variant: both,
      );

      testWidgets(
        'a list too short to scroll closes it too',
        (tester) async {
          await _open(tester, physics, count: 4);
          await tester.timedDrag(
            find.byKey(_sheet),
            const Offset(0, 150),
            const Duration(milliseconds: 600),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(_sheet), findsNothing);
        },
        variant: both,
      );

      testWidgets(
        'a push past the end of the list keeps the sheet',
        (tester) async {
          await _open(tester, physics);
          final rest = _top(tester);
          _list.jumpTo(_list.position.maxScrollExtent);
          await tester.pump();
          final finger = await tester.startGesture(const Offset(200, 600));
          await _move(tester, finger, -200);
          expect(_top(tester), moreOrLessEquals(rest, epsilon: 0.5));
          await finger.up();
          await tester.pumpAndSettle();
          expect(_list.offset, _list.position.maxScrollExtent);
          expect(_top(tester), moreOrLessEquals(rest, epsilon: 0.5));
        },
        variant: both,
      );
    });
  }

  testWidgets(
    'a list that never scrolls still moves the sheet',
    (tester) async {
      await _open(tester, const NeverScrollableScrollPhysics());
      await tester.timedDrag(
        find.byKey(_sheet),
        const Offset(0, 400),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
    },
    variant: TargetPlatformVariant.mobile(),
  );
}
