import 'dart:ui' show ImageFilter;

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
      maxExtentFactor: 1,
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

  testWidgets('leaves without a jump, also while it is entering',
      (tester) async {
    final home = await _pumpHome(tester);
    home.showDismissibleSheet<void>(builder: (_, __) => _short());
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
    await tester.pump(const Duration(milliseconds: 125));
    final before = _top(tester);
    expect(before, inExclusiveRange(400, 450));
    Navigator.of(home).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(_top(tester), moreOrLessEquals(before, epsilon: 5));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheet), findsNothing);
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
      barrierBlur: 8,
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
        barrierBlur: barrierBlur,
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

  testWidgets('floats with a margin and leaves the screen completely',
      (tester) async {
    final home = await _pumpHome(tester);
    home.showDismissibleSheet<void>(
      maxExtentFactor: 1,
      margin: const EdgeInsets.fromLTRB(10, 20, 10, 40),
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
                  maxWidth: value == 'one' ? 640 : 300,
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
