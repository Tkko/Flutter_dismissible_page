import 'dart:ui' show PointerDeviceKind;

import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _half = DismissibleSheetDetent.fraction(0.5);
const _full = DismissibleSheetDetent.fraction(0.9);

// The test screen is 800 x 600.
const _lowTop = 400.0;
const _halfTop = 300.0;
const _fullTop = 60.0;

Widget _list(ScrollController controller, {int count = 50}) => Material(
      key: _sheet,
      child: ListView.builder(
        controller: controller,
        itemExtent: 50,
        itemCount: count,
        itemBuilder: (_, index) => Text('Item $index'),
      ),
    );

Rect _rect(WidgetTester tester) => tester.getRect(find.byKey(_sheet));
double _top(WidgetTester tester) => _rect(tester).top;

Future<BuildContext> _pumpHome(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Text('Home'))),
  );
  return tester.element(find.text('Home'));
}

Future<void> _back(
  WidgetTester tester,
  String method, [
  double? progress,
]) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.backGesture.name,
    SystemChannels.backGesture.codec.encodeMethodCall(
      MethodCall(
        method,
        progress == null
            ? null
            : {
                'touchOffset': <double>[5 + 300 * progress, 300],
                'progress': progress,
                'swipeEdge': 0,
              },
      ),
    ),
    (_) {},
  );
  await tester.pump();
}

Future<void> _swipeBack(WidgetTester tester) async {
  await _back(tester, 'startBackGesture', 0);
  await _back(tester, 'updateBackGestureProgress', 0.5);
}

Future<void> _wheel(
  WidgetTester tester,
  Offset scroll, {
  Offset at = const Offset(400, 550),
}) async {
  await tester.sendEventToBinding(
    PointerScrollEvent(
      kind: PointerDeviceKind.mouse,
      position: at,
      scrollDelta: scroll,
    ),
  );
  await tester.pump();
}

void main() {
  group('the back gesture of Android', () {
    testWidgets('makes the sheet smaller, and closes it', (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(builder: (_, c) => _list(c));
      await tester.pumpAndSettle();
      final before = _rect(tester);

      await _swipeBack(tester);
      final during = _rect(tester);
      expect(during.width, inExclusiveRange(before.width - 48, before.width));
      expect(during.center.dx, before.center.dx);
      expect(during.bottom, before.bottom);
      await _back(tester, 'updateBackGestureProgress', 1);
      expect(_rect(tester).width, moreOrLessEquals(before.width - 48));

      await _back(tester, 'commitBackGesture');
      await tester.pump(const Duration(milliseconds: 100));
      // It leaves from where the gesture had it.
      expect(_rect(tester).width, moreOrLessEquals(before.width - 48));
      expect(_top(tester), greaterThan(during.top));
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('can be cancelled', (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: const [_low, _full],
        builder: (_, c) => _list(c),
      );
      await tester.pumpAndSettle();
      final before = _rect(tester);
      await _swipeBack(tester);
      expect(_top(tester), greaterThan(_lowTop));
      await _back(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(_rect(tester), before);
    });

    testWidgets('leaves a sheet with a PopScope in place', (tester) async {
      final home = await _pumpHome(tester);
      final pops = <bool>[];
      home.showDismissibleSheet<void>(
        builder: (_, c) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) => pops.add(didPop),
          child: _list(c),
        ),
      );
      await tester.pumpAndSettle();
      final before = _rect(tester);
      await _swipeBack(tester);
      expect(_rect(tester), before);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(_rect(tester), before);
      expect(pops, [false]);
    });

    testWidgets('brings the sheet back when the navigator refuses',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Navigator(
            // onDidRemovePage can't refuse a pop.
            // ignore: deprecated_member_use
            onPopPage: (_, __) => false,
            pages: [
              const MaterialPage<void>(child: Text('Home')),
              DismissibleSheetPage<void>(builder: (_, c) => _list(c)),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final before = _rect(tester);
      await _swipeBack(tester);
      expect(_rect(tester), isNot(before));
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(_rect(tester), before);
    });

    testWidgets('closes only the topmost of two sheets', (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(builder: (_, c) => _list(c));
      await tester.pumpAndSettle();
      final below = _rect(tester);
      home.showDismissibleSheet<void>(
        builder: (_, __) => const SizedBox(height: 100, child: Text('Second')),
      );
      await tester.pumpAndSettle();
      await _swipeBack(tester);
      expect(_rect(tester), below);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsNothing);
      expect(_rect(tester), below);
    });

    testWidgets('goes to a page in the sheet first', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          // The default in newer versions of Flutter only.
          theme: ThemeData(
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
              },
            ),
          ),
          home: const Scaffold(body: Text('Home')),
        ),
      );
      final home = tester.element(find.text('Home'));
      home.showDismissibleSheet<void>(
        builder: (_, __) => Navigator(
          key: _sheet,
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const Text('Inner')),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final before = _rect(tester);
      await _swipeBack(tester);
      expect(_rect(tester), before);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('Inner'), findsNothing);
      expect(find.text('Open'), findsOneWidget);

      await _swipeBack(tester);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
    });

    testWidgets('is not for a sheet below a dialog of the root navigator',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Navigator(
            onGenerateRoute: (_) =>
                MaterialPageRoute<void>(builder: (_) => const Text('Home')),
          ),
        ),
      );
      final home = tester.element(find.text('Home'));
      home.showDismissibleSheet<void>(builder: (_, c) => _list(c));
      await tester.pumpAndSettle();
      showDialog<void>(context: home, builder: (_) => const Text('Dialog'));
      await tester.pumpAndSettle();
      final before = _rect(tester);
      await _swipeBack(tester);
      expect(_rect(tester), before);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('Dialog'), findsNothing);
      expect(_rect(tester), before);
    });

    testWidgets('leaves a persistent sheet alone', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: DismissibleSheet(builder: (_, c) => _list(c))),
      );
      final before = _rect(tester);
      await _swipeBack(tester);
      expect(_rect(tester), before);
      await _back(tester, 'cancelBackGesture');
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('without animations', () {
    Future<DismissibleSheetController> open(
      WidgetTester tester, {
      required bool disabled,
    }) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: disabled);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: const [_low, _full],
        sheetController: controller,
        builder: (_, c) => _list(c),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    for (final disabled in [true, false]) {
      testWidgets('it ${disabled ? 'jumps' : 'moves'} to a detent',
          (tester) async {
        final controller = await open(tester, disabled: disabled);
        controller.animateTo(_full);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(
          _top(tester),
          disabled ? _fullTop : inExclusiveRange(_fullTop, _lowTop),
        );
        await tester.pumpAndSettle();
        expect(_top(tester), _fullTop);
      });
    }

    testWidgets('it still follows the finger, and closes', (tester) async {
      await open(tester, disabled: true);
      final gesture = await tester.startGesture(const Offset(400, 450));
      await gesture.moveBy(const Offset(0, 30));
      await gesture.moveBy(const Offset(0, 100));
      await tester.pump();
      expect(_top(tester), greaterThan(_lowTop + 90));
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.moveBy(Offset.zero);
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
    });
  });

  group('the escape key', () {
    for (final dismissible in [true, false]) {
      testWidgets('closes a sheet with barrierDismissible: $dismissible',
          (tester) async {
        final home = await _pumpHome(tester);
        home.showDismissibleSheet<void>(
          barrierDismissible: dismissible,
          builder: (_, controller) => _list(controller),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(_sheet), dismissible ? findsNothing : findsOneWidget);
        expect(find.text('Home'), findsOneWidget);
      });
    }
  });

  group('a mouse wheel', () {
    const down = Offset(0, 120);
    const detents = [_low, _half, _full];

    testWidgets('opens the sheet detent by detent, then scrolls to the end',
        (tester) async {
      final home = await _pumpHome(tester);
      late ScrollController list;
      home.showDismissibleSheet<void>(
        detents: detents,
        builder: (_, c) => _list(list = c),
      );
      await tester.pumpAndSettle();
      await _wheel(tester, down);
      // One more while it moves does not take it further.
      await _wheel(tester, down);
      await tester.pumpAndSettle();
      expect(_top(tester), _halfTop);
      await _wheel(tester, down);
      await tester.pumpAndSettle();
      expect(_top(tester), _fullTop);
      expect(list.offset, 0);

      for (var i = 0; i < 30; i++) {
        await _wheel(tester, down);
      }
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Item 49')).top, lessThan(600));

      // Back up it only scrolls the list.
      for (var i = 0; i < 30; i++) {
        await _wheel(tester, -down);
      }
      await tester.pumpAndSettle();
      expect(list.offset, 0);
      expect(_top(tester), _fullTop);
    });

    testWidgets('opens it with a list too short to scroll', (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: detents,
        builder: (_, c) => _list(c, count: 2),
      );
      await tester.pumpAndSettle();
      await _wheel(tester, down);
      await tester.pumpAndSettle();
      expect(_top(tester), _halfTop);
    });

    testWidgets('opens a top sheet the other way', (tester) async {
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        side: DismissiblePageSide.up,
        detents: detents,
        builder: (_, c) => _list(c),
      );
      await tester.pumpAndSettle();
      expect(_rect(tester).bottom, 200);
      await _wheel(tester, -down, at: const Offset(400, 100));
      await tester.pumpAndSettle();
      expect(_rect(tester).bottom, 300);
    });

    testWidgets('only scrolls the list without enableDrag', (tester) async {
      final home = await _pumpHome(tester);
      late ScrollController list;
      home.showDismissibleSheet<void>(
        detents: detents,
        enableDrag: false,
        builder: (_, c) => _list(list = c),
      );
      await tester.pumpAndSettle();
      await _wheel(tester, down);
      await tester.pumpAndSettle();
      expect(_top(tester), _lowTop);
      expect(list.offset, 120);
    });
  });
}
