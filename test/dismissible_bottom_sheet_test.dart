import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');

// The test screen is 800 x 600, so a full sheet is 540 tall.
const _fullTop = 60.0;

Widget _list(
  ScrollController controller, {
  ScrollPhysics? physics,
}) =>
    Material(
      key: _sheet,
      child: ListView.builder(
        controller: controller,
        physics: physics,
        itemExtent: 50,
        itemCount: 50,
        itemBuilder: (_, index) => Text('Item $index'),
      ),
    );

Widget _short() => const Material(
      key: _sheet,
      child: SizedBox(height: 200, child: Center(child: Text('Short'))),
    );

Future<BuildContext> _pumpHome(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Text('Home'))),
  );
  return tester.element(find.text('Home'));
}

double _top(WidgetTester tester) => tester.getTopLeft(find.byKey(_sheet)).dy;

double _barrierAlpha(WidgetTester tester) =>
    tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).last.color!.a;

/// Drags by [dy] in small steps and holds still before the finger lifts.
Future<TestGesture> _pull(WidgetTester tester, Offset from, double dy) async {
  final gesture = await tester.startGesture(from);
  for (var i = 0; i < 20; i++) {
    await gesture.moveBy(Offset(0, dy / 20));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 300));
  await gesture.moveBy(Offset.zero);
  return gesture;
}

void main() {
  for (final physics in const [
    ClampingScrollPhysics(),
    BouncingScrollPhysics(),
  ]) {
    group('list with ${physics.runtimeType}', () {
      testWidgets('a pull from its top closes the sheet', (tester) async {
        final home = await _pumpHome(tester);
        var closed = false;
        home
            .showDismissibleBottomSheet<void>(
              builder: (_, controller) => _list(controller, physics: physics),
            )
            .then((_) => closed = true);
        await tester.pumpAndSettle();
        expect(_top(tester), _fullTop);
        final alpha = _barrierAlpha(tester);

        final gesture = await _pull(tester, const Offset(400, 200), 300);
        expect(_top(tester), greaterThan(_fullTop + 200));
        expect(_barrierAlpha(tester), lessThan(alpha));

        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byKey(_sheet), findsNothing);
        expect(find.text('Home'), findsOneWidget);
        expect(closed, isTrue);
      });

      testWidgets('a short pull returns the sheet', (tester) async {
        final home = await _pumpHome(tester);
        home.showDismissibleBottomSheet<void>(
          builder: (_, controller) => _list(controller, physics: physics),
        );
        await tester.pumpAndSettle();
        final alpha = _barrierAlpha(tester);

        final gesture = await _pull(tester, const Offset(400, 200), 100);
        expect(_top(tester), greaterThan(_fullTop));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(_top(tester), _fullTop);
        expect(_barrierAlpha(tester), alpha);
      });

      testWidgets('a scrolled list scrolls instead', (tester) async {
        final home = await _pumpHome(tester);
        late ScrollController list;
        home.showDismissibleBottomSheet<void>(
          builder: (_, controller) {
            list = controller;
            return _list(controller, physics: physics);
          },
        );
        await tester.pumpAndSettle();
        list.jumpTo(1000);
        await tester.pump();

        final gesture = await _pull(tester, const Offset(400, 200), 300);
        expect(_top(tester), _fullTop);
        expect(list.offset, lessThan(1000));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(_top(tester), _fullTop);
      });
    });
  }

  testWidgets('sizes to its content and stays at the bottom', (tester) async {
    final home = await _pumpHome(tester);
    home.showDismissibleBottomSheet<void>(builder: (_, __) => _short());
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(_sheet)),
      const Rect.fromLTRB(80, 400, 720, 600),
    );
  });

  testWidgets('stays above the keyboard and below the status bar',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 600);
    tester.view.padding = const FakeViewPadding(top: 40);
    addTearDown(tester.view.reset);
    final home = await _pumpHome(tester);
    home.showDismissibleBottomSheet<void>(
      maxHeightFactor: 1,
      builder: (_, controller) => _list(controller),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(_sheet)),
      const Rect.fromLTRB(0, 40, 400, 600),
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(_sheet)),
      const Rect.fromLTRB(0, 40, 400, 350),
    );
  });

  testWidgets('a tap outside closes it, unless disabled', (tester) async {
    final home = await _pumpHome(tester);
    home.showDismissibleBottomSheet<void>(builder: (_, __) => _short());
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 500));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsOneWidget);
    await tester.tapAt(const Offset(400, 100));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsNothing);

    home.showDismissibleBottomSheet<void>(
      barrierDismissible: false,
      builder: (_, __) => _short(),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 100));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsOneWidget);
  });

  testWidgets('leaves without a jump, also while it is entering',
      (tester) async {
    final home = await _pumpHome(tester);
    home.showDismissibleBottomSheet<void>(builder: (_, __) => _short());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    var last = _top(tester);
    expect(last, inExclusiveRange(400, 600));

    await tester.tapAt(const Offset(400, 100));
    // It winds up a little first, then only moves down and off the screen.
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 8));
      if (find.byKey(_sheet).evaluate().isEmpty) break;
      final top = _top(tester);
      expect(top, greaterThan(last - 10));
      last = top;
    }
    expect(find.byKey(_sheet), findsNothing);
    expect(last, greaterThanOrEqualTo(600));
  });

  testWidgets('Navigator.pop slides it away and returns the result',
      (tester) async {
    final home = await _pumpHome(tester);
    final result = home.showDismissibleBottomSheet<int>(
      builder: (_, __) => _short(),
    );
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('Short'))).pop(7);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_top(tester), inExclusiveRange(400, 600));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsNothing);
    expect(await result, 7);
  });

  testWidgets('a PopScope blocks a swipe and a tap outside', (tester) async {
    final home = await _pumpHome(tester);
    final attempts = <bool>[];
    home.showDismissibleBottomSheet<void>(
      builder: (_, __) => PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) => attempts.add(didPop),
        child: _short(),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await _pull(tester, const Offset(400, 450), 140);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_top(tester), 400);
    expect(attempts, [false]);

    await tester.tapAt(const Offset(400, 100));
    await tester.pumpAndSettle();
    expect(_top(tester), 400);
    expect(attempts, [false, false]);
  });

  testWidgets('a lone button does not take over the sheet for screen readers',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _pumpHome(tester);
    home.showDismissibleBottomSheet<void>(
      semanticLabel: 'Comments',
      builder: (_, __) => SizedBox(
        height: 200,
        child: Align(
          alignment: Alignment.topRight,
          child: Semantics(
            button: true,
            label: 'Close',
            child: GestureDetector(
              onTap: () {},
              child: const SizedBox.square(dimension: 48),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('Comments'), findsOne);
    final button = tester.getSemantics(
      find.bySemanticsLabel(RegExp('Close')),
    );
    expect(button.label, 'Close');
    expect(button.rect.size, const Size(48, 48));
    semantics.dispose();
  });

  testWidgets('uses the themes of the context that opens it', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DefaultTextStyle(
          style: TextStyle(fontSize: 33),
          child: Text('Home'),
        ),
      ),
    );
    tester.element(find.text('Home')).showDismissibleBottomSheet<void>(
          builder: (context, _) =>
              Text('${DefaultTextStyle.of(context).style.fontSize}'),
        );
    await tester.pumpAndSettle();
    expect(find.text('33.0'), findsOneWidget);
  });
}
