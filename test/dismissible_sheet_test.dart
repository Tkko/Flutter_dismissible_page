import 'dart:math' show max;
import 'dart:ui' show ImageByteFormat, ImageFilter;

import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');

// The test screen is 800 x 600, so a full sheet is 540 tall.
const _fullTop = 60.0;

const _frame = Duration(milliseconds: 16);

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
            .showDismissibleSheet<void>(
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
        home.showDismissibleSheet<void>(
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
        home.showDismissibleSheet<void>(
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
    home.showDismissibleSheet<void>(builder: (_, __) => _short());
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
    home.showDismissibleSheet<void>(
      style: const DismissibleSheetStyle(
        maxExtentFactor: 1,
      ),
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
    home.showDismissibleSheet<void>(builder: (_, __) => _short());
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 500));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsOneWidget);
    await tester.tapAt(const Offset(400, 100));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsNothing);

    home.showDismissibleSheet<void>(
      barrierDismissible: false,
      builder: (_, __) => _short(),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 100));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsOneWidget);
  });

  testWidgets('a double tap on what opens it does not close it',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Align(
            alignment: Alignment.topCenter,
            child: TextButton(
              onPressed: () => context.showDismissibleSheet<void>(
                builder: (_, __) => _short(),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    final at = tester.getCenter(find.text('Open'));
    await tester.tapAt(at);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsOneWidget);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsNothing);
  });

  group('the keyboard', () {
    const phone = Size(400, 800);
    late double inset;

    Widget field(Key key, FocusNode focus) => Builder(
          builder: (context) {
            if (key == _sheet) {
              inset = DismissibleSheet.keyboardInsetOf(context);
            }
            return Material(
              key: key,
              child: SafeArea(
                top: false,
                child:
                    SizedBox(height: 100, child: TextField(focusNode: focus)),
              ),
            );
          },
        );

    void keyboard(WidgetTester tester, double height) => tester.view
      ..viewInsets = FakeViewPadding(bottom: height)
      ..padding = FakeViewPadding(bottom: max(0, 34 - height));

    Future<(FocusNode, BuildContext)> open(WidgetTester tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = phone
        ..viewPadding = const FakeViewPadding(bottom: 34);
      keyboard(tester, 0);
      addTearDown(tester.view.reset);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        builder: (_, __) => field(_sheet, focus),
      );
      await tester.pumpAndSettle();
      return (focus, home);
    }

    testWidgets('is known to the content', (tester) async {
      final (focus, _) = await open(tester);
      expect(inset, 0);
      focus.requestFocus();
      keyboard(tester, 300);
      await tester.pumpAndSettle();
      expect(inset, 300);
      keyboard(tester, 0);
      await tester.pumpAndSettle();
      expect(inset, 0);
    });

    testWidgets('has the color of the sheet behind it', (tester) async {
      const color = Color(0xFF00FF00);
      Future<Color> pixel(double x, double y) async {
        final image = await tester.runAsync(
          () => captureImage(tester.element(find.byType(MaterialApp))),
        );
        final data = await tester.runAsync(image!.toByteData);
        final width = image.width;
        image.dispose();
        final i = (y.toInt() * width + x.toInt()) * 4;
        return Color.fromARGB(
          data!.getUint8(i + 3),
          data.getUint8(i),
          data.getUint8(i + 1),
          data.getUint8(i + 2),
        );
      }

      final (focus, home) = await open(tester);
      Navigator.of(home).pop();
      await tester.pumpAndSettle();
      for (final (margin, side, isPainted) in [
        (0.0, DismissiblePageSide.down, true),
        (0.0, DismissiblePageSide.end, true),
        (20.0, DismissiblePageSide.down, false),
      ]) {
        home.showDismissibleSheet<void>(
          side: side,
          style: DismissibleSheetStyle(
            edgeColor: color,
            margin: EdgeInsets.only(bottom: margin),
          ),
          builder: (_, __) => field(_sheet, focus),
        );
        await tester.pumpAndSettle();
        focus.requestFocus();
        keyboard(tester, 300);
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.byKey(_sheet));
        expect(rect.bottom, 500 - margin);
        for (final y in [502.0, 798.0]) {
          expect(await pixel(398, y), isPainted ? color : isNot(color));
        }
        keyboard(tester, 0);
        Navigator.of(home).pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('of a sheet on top moves only that one', (tester) async {
      final (_, home) = await open(tester);
      final rest = tester.getRect(find.byKey(_sheet));
      const top = Key('top');
      final focus = FocusNode();
      addTearDown(focus.dispose);
      home.showDismissibleSheet<void>(builder: (_, __) => field(top, focus));
      await tester.pumpAndSettle();
      focus.requestFocus();
      for (final height in [20.0, 150.0, 300.0]) {
        keyboard(tester, height);
        await tester.pump(_frame);
        expect(tester.getRect(find.byKey(_sheet)), rest);
      }
      expect(tester.getRect(find.byKey(top)).bottom, 500);
      expect(inset, 0);

      // The sheet goes before its keyboard does.
      Navigator.of(home).pop();
      for (final height in [300.0, 150.0, 20.0, 0.0]) {
        keyboard(tester, height);
        await tester.pump(_frame);
        expect(tester.getRect(find.byKey(_sheet)), rest);
      }
      await tester.pumpAndSettle();
      expect(find.byKey(top), findsNothing);
    });

    testWidgets('of its own field keeps it up below a dialog', (tester) async {
      final (focus, home) = await open(tester);
      focus.requestFocus();
      keyboard(tester, 300);
      await tester.pumpAndSettle();
      showDialog<void>(context: home, builder: (_) => const Text('Dialog'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_sheet)).bottom, 500);
      keyboard(tester, 100);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_sheet)).bottom, 700);
    });

    testWidgets('that was for another route lifts it once it has the focus',
        (tester) async {
      final (focus, home) = await open(tester);
      showDialog<void>(context: home, builder: (_) => const Text('Dialog'));
      await tester.pumpAndSettle();
      keyboard(tester, 300);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_sheet)).bottom, 800);
      Navigator.of(home).pop();
      await tester.pumpAndSettle();
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_sheet)).bottom, 500);
    });
  });

  testWidgets('leaves without a jump, also while it is entering',
      (tester) async {
    final home = await _pumpHome(tester);
    final controller = DismissibleSheetController();
    addTearDown(controller.dispose);
    home.showDismissibleSheet<void>(
      sheetController: controller,
      builder: (_, __) => _short(),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    var last = _top(tester);
    expect(last, inExclusiveRange(400, 600));

    controller.dismiss();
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
    final result = home.showDismissibleSheet<int>(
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

  testWidgets('Navigator.pop does not make an entering sheet jump',
      (tester) async {
    final home = await _pumpHome(tester);
    home.showDismissibleSheet<void>(builder: (_, __) => _short());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final before = _top(tester);
    expect(before, inExclusiveRange(400, 450));
    Navigator.of(home).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(_top(tester), moreOrLessEquals(before, epsilon: 5));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsNothing);
  });

  group('on a later step of its own navigator', () {
    final steps = GlobalKey<NavigatorState>();
    late int asked;

    // [guard] blocks the pop of the sheet, [guardStep] that of the step.
    Future<void> open(
      WidgetTester tester, {
      bool guard = false,
      bool guardStep = false,
    }) async {
      asked = 0;
      Widget guarded(bool isGuarded, Widget child) => PopScope<Object?>(
            canPop: !isGuarded,
            onPopInvokedWithResult: (didPop, _) {
              if (isGuarded && !didPop) asked++;
            },
            child: child,
          );
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        builder: (_, __) => guarded(
          guard,
          NavigatorPopHandler(
            onPopWithResult: (_) => steps.currentState!.maybePop(),
            child: Material(
              key: _sheet,
              child: SizedBox(
                height: 300,
                child: Navigator(
                  key: steps,
                  onGenerateRoute: (_) => MaterialPageRoute<void>(
                    builder: (_) => const Text('first'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      steps.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => guarded(guardStep, const Text('second')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('second'), findsOneWidget);
    }

    final ways = <String, Future<void> Function(WidgetTester)>{
      'a swipe': (tester) => tester.fling(
            find.byKey(_sheet),
            const Offset(0, 200),
            2000,
          ),
      'a tap outside': (tester) => tester.tapAt(const Offset(20, 20)),
    };
    for (final MapEntry(key: name, value: leave) in ways.entries) {
      testWidgets('$name closes it', (tester) async {
        await open(tester);
        await leave(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(_sheet), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name asks a PopScope around the steps', (tester) async {
        await open(tester, guard: true);
        await leave(tester);
        await tester.pumpAndSettle();
        expect(asked, 1);
        expect(find.text('second'), findsOneWidget);
      });

      testWidgets('$name asks a PopScope in the step', (tester) async {
        await open(tester, guardStep: true);
        await leave(tester);
        await tester.pumpAndSettle();
        expect(asked, 1);
        expect(find.text('second'), findsOneWidget);
      });
    }

    for (final MapEntry(key: name, value: leave) in ways.entries) {
      testWidgets('$name first removes a local history entry', (tester) async {
        await open(tester);
        var removed = 0;
        ModalRoute.of(tester.element(find.byKey(_sheet)))!.addLocalHistoryEntry(
          LocalHistoryEntry(onRemove: () => removed++),
        );
        await tester.pump();
        final rest = _top(tester);
        await leave(tester);
        await tester.pump();
        expect(removed, 1);
        // It does not leave and come back.
        for (var i = 0; i < 30; i++) {
          await tester.pump(_frame);
          expect(
            _top(tester),
            // A swipe keeps its speed for a moment, as with a PopScope.
            name == 'a tap outside' ? rest : lessThan(rest + 230),
          );
        }
        await tester.pumpAndSettle();
        expect(_top(tester), rest);
        expect(find.text('second'), findsOneWidget);
        await leave(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(_sheet), findsNothing);
      });
    }

    testWidgets('the back button goes back a step', (tester) async {
      await open(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('first'), findsOneWidget);
      expect(find.text('second'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
    });
  });

  testWidgets('a PopScope blocks a swipe and a tap outside', (tester) async {
    final home = await _pumpHome(tester);
    final attempts = <bool>[];
    home.showDismissibleSheet<void>(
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
    home.showDismissibleSheet<void>(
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
    tester.element(find.text('Home')).showDismissibleSheet<void>(
          builder: (context, _) =>
              Text('${DefaultTextStyle.of(context).style.fontSize}'),
        );
    await tester.pumpAndSettle();
    expect(find.text('33.0'), findsOneWidget);
  });

  testWidgets('a local history entry goes before the sheet', (tester) async {
    final home = await _pumpHome(tester);
    var removed = 0;
    home.showDismissibleSheet<void>(builder: (_, __) => _short());
    await tester.pumpAndSettle();
    ModalRoute.of(tester.element(find.text('Short')))!
        .addLocalHistoryEntry(LocalHistoryEntry(onRemove: () => removed++));
    await tester.pump();

    var gesture = await _pull(tester, const Offset(400, 450), 140);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(removed, 1);
    expect(_top(tester), 400);

    gesture = await _pull(tester, const Offset(400, 450), 140);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsNothing);
  });

  group('in a navigator with pages', () {
    late bool allowPop;
    late List<Page<void>> pages;
    late StateSetter rebuild;

    Future<void> pumpPages(WidgetTester tester) async {
      allowPop = false;
      pages = [
        const MaterialPage<void>(child: Text('Home')),
        DismissibleSheetPage<void>(
          key: const ValueKey('sheet'),
          builder: (_, __) => _short(),
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (_, setState) {
              rebuild = setState;
              return Navigator(
                pages: List.of(pages),
                // As go_router does. onDidRemovePage can't refuse a pop.
                // ignore: deprecated_member_use
                onPopPage: (route, result) {
                  if (!allowPop) return false;
                  pages.removeLast();
                  return route.didPop(result);
                },
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('comes back when a swipe or a tap outside is refused',
        (tester) async {
      await pumpPages(tester);
      final alpha = _barrierAlpha(tester);

      var gesture = await _pull(tester, const Offset(400, 450), 140);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_top(tester), 400);
      expect(_barrierAlpha(tester), alpha);

      await tester.tapAt(const Offset(400, 100));
      await tester.pumpAndSettle();
      expect(_top(tester), 400);

      // It still works afterwards.
      allowPop = true;
      gesture = await _pull(tester, const Offset(400, 450), 140);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
    });

    testWidgets('slides away when a refused pop is allowed later',
        (tester) async {
      await pumpPages(tester);
      final gesture = await _pull(tester, const Offset(400, 450), 140);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_top(tester), 400);

      rebuild(() => pages.removeLast());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_top(tester), inExclusiveRange(400, 600));
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
    });

    testWidgets('stays when it is the only route', (tester) async {
      final removed = <Page<Object?>>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Navigator(
            onDidRemovePage: removed.add,
            pages: [DismissibleSheetPage<void>(builder: (_, __) => _short())],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gesture = await _pull(tester, const Offset(400, 450), 140);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_top(tester), 400);
      await tester.tapAt(const Offset(400, 100));
      await tester.pumpAndSettle();
      expect(_top(tester), 400);
      expect(removed, isEmpty);
    });

    testWidgets('stays when it is dismissed below another route',
        (tester) async {
      await pumpPages(tester);
      final sheet = tester.element(find.text('Short'));
      showDialog<void>(
        context: sheet,
        useRootNavigator: false,
        builder: (_) => const Text('Dialog'),
      );
      await tester.pumpAndSettle();
      DismissiblePage.dismiss(sheet);
      await tester.pumpAndSettle();
      expect(find.text('Dialog'), findsOneWidget);
      expect(_top(tester), 400);
    });
  });

  group('heroes', () {
    const hero = Key('hero');

    Widget box(double size) => Align(
          alignment: Alignment.topLeft,
          child: SizedBox.square(
            dimension: size,
            child: const Hero(
              tag: 'tag',
              child: ColoredBox(key: hero, color: Color(0xffff0000)),
            ),
          ),
        );

    Future<(BuildContext, _PageLog)> pump(WidgetTester tester) async {
      final log = _PageLog();
      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [log],
          home: Scaffold(body: box(50)),
        ),
      );
      log.pushed = 0;
      return (tester.element(find.byType(Scaffold)), log);
    }

    Widget sheet() => Material(
          key: _sheet,
          child: SizedBox(height: 300, child: box(200)),
        );

    testWidgets('fly in, and back from where the sheet is released',
        (tester) async {
      final (home, _) = await pump(tester);
      home.showDismissibleSheet<void>(
        enableHeroes: true,
        builder: (_, __) => sheet(),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(hero), findsOneWidget);
      expect(tester.getSize(find.byKey(hero)).width, inExclusiveRange(50, 200));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(hero)), const Offset(80, 300));

      final gesture = await _pull(tester, const Offset(400, 350), 200);
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final start = tester.getTopLeft(find.byKey(hero)).dy;
      expect(start, inInclusiveRange(440, 500));
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getTopLeft(find.byKey(hero)).dy, lessThan(start));
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
      expect(
        tester.getRect(find.byKey(hero)),
        const Rect.fromLTWH(0, 0, 50, 50),
      );
    });

    testWidgets('stay in place by default, and the sheet is no page',
        (tester) async {
      final (home, log) = await pump(tester);
      home.showDismissibleSheet<void>(builder: (_, __) => sheet());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(hero), findsNWidgets(2));
      expect(log.pushed, 0);
    });
  });

  testWidgets('without enableDrag only the list scrolls', (tester) async {
    final home = await _pumpHome(tester);
    late ScrollController list;
    home.showDismissibleSheet<void>(
      enableDrag: false,
      builder: (_, controller) => _list(list = controller),
    );
    await tester.pumpAndSettle();
    var gesture = await _pull(tester, const Offset(400, 200), 300);
    expect(_top(tester), _fullTop);
    await gesture.up();
    // The list bounces.
    await tester.pumpAndSettle();
    gesture = await _pull(tester, const Offset(400, 400), -200);
    expect(list.offset, greaterThan(100));
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 20));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsNothing);
  });

  for (final dismiss in [true, false]) {
    testWidgets('a drag ${dismiss ? 'closes' : 'keeps'} the keyboard',
        (tester) async {
      final home = await _pumpHome(tester);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      home.showDismissibleSheet<void>(
        dismissKeyboardOnDrag: dismiss,
        builder: (_, __) => Material(
          key: _sheet,
          child: SizedBox(
            height: 300,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: TextField(focusNode: focus),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      final gesture = await _pull(tester, const Offset(400, 350), 40);
      expect(focus.hasFocus, !dismiss);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('the blur follows the drag', (tester) async {
    final home = await _pumpHome(tester);
    BackdropFilter? blur() => tester
        .widgetList<BackdropFilter>(find.byType(BackdropFilter))
        .lastOrNull;
    home.showDismissibleSheet<void>(
      style: const DismissibleSheetStyle(
        barrierBlur: 8,
      ),
      builder: (_, __) => _short(),
    );
    await tester.pumpAndSettle();
    final open = blur()!.filter;
    expect(open, ImageFilter.blur(sigmaX: 8, sigmaY: 8));
    final gesture = await _pull(tester, const Offset(400, 450), 100);
    expect(blur()!.filter, isNot(open));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(blur(), isNull);
  });

  // Weak blurs take a slow phone twice as long as strong ones.
  for (final (barrierBlur, pixelRatio, least) in [
    (8.0, 3.0, 2.0),
    (8.0, 1.0, 3.0),
    // Weak on purpose.
    (1.0, 3.0, 0.0),
  ]) {
    testWidgets('a blur of $barrierBlur at $pixelRatio skips weak ones',
        (tester) async {
      tester.view.devicePixelRatio = pixelRatio;
      tester.view.physicalSize = const Size(800, 600) * pixelRatio;
      addTearDown(tester.view.reset);
      final home = await _pumpHome(tester);
      final sigmas = <double>{};
      Future<void> watch() async {
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          for (final blur in tester.widgetList<BackdropFilter>(
            find.byType(BackdropFilter),
          )) {
            final sigma = RegExp(r'\d[\d.]*').firstMatch('${blur.filter}')!;
            if (blur.enabled) sigmas.add(double.parse(sigma[0]!));
          }
        }
      }

      home.showDismissibleSheet<void>(
        style: DismissibleSheetStyle(
          barrierBlur: barrierBlur,
        ),
        builder: (_, __) => _short(),
      );
      await watch();
      Navigator.of(home).pop();
      await watch();
      expect(sigmas, contains(barrierBlur));
      expect(sigmas.length, greaterThan(3));
      if (least > 0) {
        expect(sigmas, contains(least));
        expect(sigmas, everyElement(greaterThanOrEqualTo(least)));
      } else {
        expect(sigmas, contains(lessThan(0.5)));
      }
    });
  }

  // It used to go from nothing to the weakest fast one in a single frame.
  for (final pixelRatio in [2.0, 3.0]) {
    testWidgets('a blur of 3 fades without a step at $pixelRatio',
        (tester) async {
      tester.view.devicePixelRatio = pixelRatio;
      tester.view.physicalSize = const Size(400, 600) * pixelRatio;
      addTearDown(tester.view.reset);
      final screen = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: screen,
          child: const MaterialApp(
            home: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: ColoredBox(color: Color(0xffffffff))),
                Expanded(child: ColoredBox(color: Color(0xff000000))),
              ],
            ),
          ),
        ),
      );
      tester.element(find.byType(Row)).showDismissibleSheet<void>(
            style: const DismissibleSheetStyle(
              barrierBlur: 3,
              barrierColor: Color(0x00000000),
            ),
            builder: (_, __) => const SizedBox(key: _sheet, height: 300),
          );
      await tester.pumpAndSettle();

      // How much of the white half is one pixel into the black one.
      Future<int> bleed() async => (await tester.runAsync(() async {
            final boundary = screen.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: pixelRatio);
            final bytes =
                (await image.toByteData(format: ImageByteFormat.rawRgba))!;
            final pixel =
                100 * image.width + image.width ~/ 2 + pixelRatio.toInt();
            image.dispose();
            return bytes.getUint8(pixel * 4);
          }))!;

      final gesture = await tester.startGesture(const Offset(200, 320));
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      final seen = [await bleed()];
      expect(seen.first, greaterThan(50));
      while (_top(tester) < 595) {
        await gesture.moveBy(const Offset(0, 5));
        await tester.pump();
        seen.add(await bleed());
      }
      expect(seen.last, 0);
      for (var i = 1; i < seen.length; i++) {
        expect(seen[i - 1] - seen[i], inInclusiveRange(-1, 8), reason: '$seen');
      }
      await gesture.up();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('floats with a margin and leaves the screen completely',
      (tester) async {
    final home = await _pumpHome(tester);
    home.showDismissibleSheet<void>(
      style: const DismissibleSheetStyle(
        maxExtentFactor: 1,
        margin: EdgeInsets.fromLTRB(10, 20, 10, 40),
      ),
      builder: (_, controller) => _list(controller),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(_sheet)),
      const Rect.fromLTRB(80, 20, 720, 560),
    );

    // The margin belongs to the barrier.
    await tester.tapAt(const Offset(400, 580));
    await tester.pump();
    var last = 0.0;
    while (find.byKey(_sheet).evaluate().isNotEmpty) {
      last = _top(tester);
      await tester.pump(const Duration(milliseconds: 8));
    }
    expect(last, greaterThan(565));
  });

  testWidgets('a tap on a gap in the content does not close it',
      (tester) async {
    final home = await _pumpHome(tester);
    home.showDismissibleSheet<void>(
      builder: (_, __) => const SizedBox(key: _sheet, height: 200),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 500));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsOneWidget);
  });

  testWidgets('pages reach an open route when they change', (tester) async {
    late StateSetter rebuild;
    var text = 'one';
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (_, setState) {
            rebuild = setState;
            final value = text;
            return Navigator(
              onDidRemovePage: (_) {},
              pages: [
                const MaterialPage<void>(child: Text('Home')),
                TransparentPage<void>(
                  key: const ValueKey('page'),
                  child: Text('page $value'),
                ),
                DismissibleSheetPage<void>(
                  key: const ValueKey('sheet'),
                  style: DismissibleSheetStyle(
                    maxWidth: value == 'one' ? 640 : 300,
                  ),
                  builder: (_, __) => SizedBox(
                    key: _sheet,
                    height: 100,
                    child: Text('sheet $value'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Neither hides what is below.
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('page one'), findsOneWidget);
    expect(tester.getSize(find.byKey(_sheet)).width, 640);

    rebuild(() => text = 'two');
    await tester.pumpAndSettle();
    expect(find.text('page two'), findsOneWidget);
    expect(find.text('sheet two'), findsOneWidget);
    expect(tester.getSize(find.byKey(_sheet)).width, 300);
  });
}

/// Counts pages the way analytics packages do.
class _PageLog extends NavigatorObserver {
  int pushed = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) pushed++;
  }
}
