import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _half = DismissibleSheetDetent.fraction(0.5);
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

class _CountingPainter extends CustomPainter {
  _CountingPainter(this.onPaint);

  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}

void main() {
  for (final color in [null, Colors.white]) {
    testWidgets('moving does not paint the content again, edgeColor: $color',
        (tester) async {
      final home = await _pumpHome(tester);
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      var paints = 0;
      home.showDismissibleSheet<void>(
        detents: const [_low, _half, _full],
        initialDetent: _half,
        sheetController: controller,
        style: DismissibleSheetStyle(edgeColor: color),
        builder: (_, __) => Material(
          key: _sheet,
          child: CustomPaint(
            painter: _CountingPainter(() => paints++),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(paints, greaterThan(0));

      final gesture = await tester.startGesture(const Offset(400, 400));
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump(_frame);
      final visible = _visible(tester);
      paints = 0;
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump(_frame);
      }
      expect(_visible(tester), greaterThan(visible + 40));
      expect(paints, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      controller.animateTo(_low);
      await tester.pump();
      paints = 0;
      await tester.pump(_frame);
      await tester.pump(_frame);
      expect(_visible(tester), greaterThan(200));
      await tester.pumpAndSettle();
      expect(_visible(tester), 200);
      expect(paints, 0);
    });
  }

  testWidgets('a drag between detents rebuilds neither barrier nor semantics',
      (tester) async {
    final home = await _pumpHome(tester);
    home.showDismissibleSheet<void>(
      detents: const [_low, _half, _full],
      initialDetent: _half,
      semanticLabel: 'Sheet',
      builder: (_, __) => const Material(key: _sheet, child: SizedBox.expand()),
    );
    await tester.pumpAndSettle();
    Widget barrier() => tester.widget(find.byType(ModalBarrier).last);
    Widget semantics() => tester.widget(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.label == 'Sheet',
          ),
        );

    final gesture = await tester.startGesture(const Offset(400, 400));
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump(_frame);
    final before = (barrier(), semantics(), _visible(tester));
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(0, -10));
      await tester.pump(_frame);
    }
    expect(_visible(tester), greaterThan(before.$3 + 40));
    expect(barrier(), same(before.$1));
    expect(semantics(), same(before.$2));
    await gesture.moveBy(const Offset(0, -100));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    // At the largest detent it can no longer grow, which has to be told.
    expect(_visible(tester), 540);
    expect(semantics(), isNot(same(before.$2)));
  });

  for (final commits in [true, false]) {
    testWidgets(
      'a drag during a back gesture is safe, commits: $commits',
      (tester) async {
        final home = await _pumpHome(tester);
        home.showDismissibleSheet<void>(
          builder: (_, __) =>
              const Material(key: _sheet, child: SizedBox(height: 300)),
        );
        await tester.pumpAndSettle();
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

        final gesture = await tester.startGesture(const Offset(400, 400));
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(0, 10));
          await tester.pump(_frame);
        }
        final dragged = _visible(tester);
        expect(dragged, lessThan(300));

        await _sendBack(
          tester,
          commits ? 'commitBackGesture' : 'cancelBackGesture',
        );
        if (commits) {
          var last = dragged;
          for (var i = 0; i < 60 && _finder.evaluate().isNotEmpty; i++) {
            await tester.pump(_frame);
            if (_finder.evaluate().isEmpty) break;
            // It shrinks towards its edge, so the scale moves it by little.
            expect(_visible(tester), lessThanOrEqualTo(last + 0.5));
            last = _visible(tester);
          }
          expect(_finder, findsNothing);
          expect(find.text('Home'), findsOneWidget);
          await gesture.up();
          await tester.pumpAndSettle();
        } else {
          await gesture.moveBy(const Offset(0, -80));
          await gesture.up();
          await tester.pumpAndSettle();
          expect(_visible(tester), 300);
          expect(tester.getSize(_finder).width, tester.getRect(_finder).width);
        }
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }
}
