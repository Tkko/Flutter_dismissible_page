import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _limited = DismissibleSheetDetent.fraction(1);
const _page = DismissibleSheetDetent.fullPage();
const _frame = Duration(milliseconds: 16);
const _screen = Rect.fromLTWH(0, 0, 800, 600);
const _statusBar = 40.0;

const _platforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

// The test screen is 800 x 600.
Rect _rect(WidgetTester tester) => tester.getRect(find.byKey(_sheet));
double _visible(WidgetTester tester) => 600 - _rect(tester).top;

double _topPadding(WidgetTester tester) =>
    MediaQuery.paddingOf(tester.element(find.byKey(_sheet))).top;

double _corner(WidgetTester tester) => tester
    .widget<ClipRRect>(
      find.ancestor(of: find.byKey(_sheet), matching: find.byType(ClipRRect)),
    )
    .borderRadius
    .resolve(TextDirection.ltr)
    .topLeft
    .x;

Future<BuildContext> _pumpHome(WidgetTester tester) async {
  tester.view.padding =
      FakeViewPadding(top: _statusBar * tester.view.devicePixelRatio);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Text('Home'))),
  );
  return tester.element(find.text('Home'));
}

Widget _list(BuildContext _, ScrollController controller) => Material(
      key: _sheet,
      child: ListView.builder(
        controller: controller,
        itemExtent: 50,
        itemCount: 50,
        itemBuilder: (_, index) => Text('Item $index'),
      ),
    );

void main() {
  group('a full page', () {
    late DismissibleSheetController sheet;
    late ScrollController list;

    Future<void> open(
      WidgetTester tester, {
      List<DismissibleSheetDetent> detents = const [_low, _page],
      DismissibleSheetDetent? initial,
      DismissiblePageSide side = DismissiblePageSide.down,
      bool enableDrag = true,
    }) async {
      sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        side: side,
        detents: detents,
        initialDetent: initial,
        sheetController: sheet,
        enableDrag: enableDrag,
        builder: (context, controller) => _list(context, list = controller),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('is only clipped while it has corners', (tester) async {
      await open(tester);
      Clip clip() => tester
          .widget<ClipRRect>(
            find.ancestor(
              of: find.byKey(_sheet),
              matching: find.byType(ClipRRect),
            ),
          )
          .clipBehavior;
      expect(clip(), Clip.antiAlias);
      sheet.animateTo(_page);
      await tester.pumpAndSettle();
      expect(clip(), Clip.none);
      final gesture = await tester.startGesture(const Offset(400, 100));
      await gesture.moveBy(const Offset(0, 40));
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump(_frame);
      expect(clip(), Clip.antiAlias);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets(
      'starts as a sheet and covers the screen after a pull',
      (tester) async {
        await open(tester);
        expect(_rect(tester).top, 400);
        expect(_rect(tester).width, 640);
        expect(_topPadding(tester), 0);
        expect(_corner(tester), 28);

        final gesture = await tester.startGesture(const Offset(400, 550));
        var width = 640.0;
        var top = 400.0;
        var content = 400.0;
        for (var i = 0; i < 50; i++) {
          await gesture.moveBy(const Offset(0, -10));
          await tester.pump(_frame);
          final rect = _rect(tester);
          // The content stays clear of the status bar.
          final padding = _topPadding(tester);
          expect(padding, rect.top > 192 ? 0 : lessThanOrEqualTo(_statusBar));
          expect(rect.top + padding, greaterThanOrEqualTo(_statusBar - 0.01));
          // It moves along all the way, and does not wait for the sheet.
          expect(
            content - (rect.top + padding),
            greaterThanOrEqualTo((top - rect.top) * 0.75 - 0.01),
          );
          top = rect.top;
          content = rect.top + padding;
          expect(rect.width, greaterThanOrEqualTo(width - 0.01));
          expect(rect.center.dx, moreOrLessEquals(400));
          width = rect.width;
        }
        expect(_rect(tester), _screen);
        expect(_corner(tester), 0);
        expect(list.offset, greaterThan(0));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(sheet.detent, _page);

        // Back to a sheet, then away.
        list.jumpTo(0);
        sheet.animateTo(_low);
        await tester.pumpAndSettle();
        expect(_rect(tester).top, 400);
        expect(_rect(tester).width, 640);
        expect(_topPadding(tester), 0);
        expect(_corner(tester), 28);
        await tester.flingFrom(
          const Offset(400, 450),
          const Offset(0, 120),
          2000,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(_sheet), findsNothing);
      },
      variant: _platforms,
    );

    testWidgets('is larger than any other detent', (tester) async {
      await open(tester, detents: const [_page, _low, _limited]);
      sheet.animateTo(_limited);
      await tester.pumpAndSettle();
      expect(_rect(tester).top, _statusBar);
      expect(_topPadding(tester), 0);
      expect(_corner(tester), 28);
      sheet.animateTo(_page);
      await tester.pumpAndSettle();
      expect(_rect(tester), _screen);
      expect(_topPadding(tester), _statusBar);
    });

    testWidgets('keeps the state of its content', (tester) async {
      await open(tester);
      final before = tester.state(find.byType(Scrollable).last);
      sheet.animateTo(_page);
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(Scrollable).last), same(before));
    });

    testWidgets('does not lay its content out again in every frame',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 1800);
      var layouts = 0;
      var builds = 0;
      sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: const [_low, _page],
        sheetController: sheet,
        builder: (_, __) {
          builds++;
          return Material(
            key: _sheet,
            child: LayoutBuilder(
              builder: (_, __) {
                layouts++;
                return const SizedBox.expand();
              },
            ),
          );
        },
      );
      await tester.pumpAndSettle();
      builds = layouts = 0;
      final gesture = await tester.startGesture(const Offset(200, 550));
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump(_frame);
      }
      expect(_rect(tester).top, lessThan(300));
      expect((builds, layouts), (0, 0));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('alone, gets its corners back while it is dragged away',
        (tester) async {
      await open(tester, detents: const [_page]);
      expect(_rect(tester), _screen);
      final gesture = await tester.startGesture(const Offset(400, 100));
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(0, 12));
        await tester.pump(_frame);
      }
      expect(_rect(tester).top, greaterThan(192));
      expect(_rect(tester).width, 800);
      expect(_corner(tester), 28);
      expect(_topPadding(tester), 0);
      await gesture.moveBy(const Offset(0, -180));
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_rect(tester), _screen);
      expect(_corner(tester), 0);
    });

    testWidgets('can not be pulled past the screen', (tester) async {
      sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        detents: const [_page],
        builder: (_, __) =>
            const Material(key: _sheet, child: SizedBox.expand()),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(const Offset(400, 500));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump(_frame);
        expect(_rect(tester), _screen);
      }
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('without a drag, pads what the sheet hides', (tester) async {
      await open(tester, enableDrag: false);
      EdgeInsets padding() =>
          MediaQuery.paddingOf(tester.element(find.byKey(_sheet)));
      expect(padding(), const EdgeInsets.only(bottom: 400));
      sheet.animateTo(_page);
      await tester.pumpAndSettle();
      expect(padding(), const EdgeInsets.only(top: _statusBar));
    });

    testWidgets('added during a drag, leaves the sheet under the finger',
        (tester) async {
      await _pumpHome(tester);
      Widget app(List<DismissibleSheetDetent> detents) => MaterialApp(
            home: DismissibleSheet(detents: detents, builder: _list),
          );
      const without = [_low, _limited];
      await tester.pumpWidget(app(without));
      final gesture = await tester.startGesture(const Offset(400, 500));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump(_frame);
      }
      final before = _rect(tester).top;
      expect(before, lessThan(400));
      for (final detents in [
        const [_low, _limited, _page],
        without,
      ]) {
        await tester.pumpWidget(app(detents));
        await tester.pump(_frame);
        expect(_rect(tester).top, moreOrLessEquals(before));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('has a semantics node as wide as the sheet', (tester) async {
      final handle = tester.ensureSemantics();
      sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      await _pumpHome(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            semanticLabel: 'Places',
            detents: const [_low, _page],
            sheetController: sheet,
            builder: _list,
          ),
        ),
      );
      double width() =>
          find.semantics.byLabel('Places').evaluate().single.rect.width;
      expect(width(), 640);
      sheet.animateTo(_page);
      await tester.pumpAndSettle();
      expect(width(), 800);
      handle.dispose();
    });

    testWidgets('measures the drag region on the visible sheet',
        (tester) async {
      await _pumpHome(tester);
      await tester.pumpWidget(
        const MaterialApp(
          home: DismissibleSheet(
            detents: [_low, _page],
            gesture: DismissiblePageGesture.sheet(
              dragRegion:
                  DismissiblePageDragRegion.edge(DismissiblePageSide.start, 60),
            ),
            builder: _list,
          ),
        ),
      );
      // The sheet starts at 80.
      await tester.dragFrom(const Offset(160, 550), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(_rect(tester).top, 400);
      await tester.dragFrom(const Offset(120, 550), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(_rect(tester), _screen);
    });

    for (final side in [DismissiblePageSide.down, DismissiblePageSide.up]) {
      testWidgets('with a margin, pads only what it covers: ${side.name}',
          (tester) async {
        await _pumpHome(tester);
        final ratio = tester.view.devicePixelRatio;
        tester.view.padding =
            FakeViewPadding(top: _statusBar * ratio, bottom: 20 * ratio);
        await tester.pumpWidget(
          MaterialApp(
            home: DismissibleSheet(
              side: side,
              style: const DismissibleSheetStyle(
                margin: EdgeInsets.all(12),
              ),
              detents: const [_page],
              builder: _list,
            ),
          ),
        );
        expect(_rect(tester), _screen.deflate(12));
        final actual = MediaQuery.paddingOf(tester.element(find.byKey(_sheet)));
        expect(actual.top, _statusBar - 12);
        expect(actual.bottom, 20 - 12);
      });
    }

    testWidgets('stays above the keyboard', (tester) async {
      await open(tester, initial: _page);
      tester.view.viewInsets =
          FakeViewPadding(bottom: 250 * tester.view.devicePixelRatio);
      await tester.pumpAndSettle();
      expect(_rect(tester), const Rect.fromLTWH(0, 0, 800, 350));
      expect(_topPadding(tester), _statusBar);
    });

    for (final side in [
      DismissiblePageSide.up,
      DismissiblePageSide.start,
      DismissiblePageSide.end,
    ]) {
      testWidgets('works at the side ${side.name}', (tester) async {
        await open(tester, side: side);
        expect(_rect(tester), isNot(_screen));
        sheet.animateTo(_page);
        await tester.pumpAndSettle();
        expect(_rect(tester), _screen);
        expect(_topPadding(tester), _statusBar);
      });
    }

    testWidgets('works in a persistent sheet', (tester) async {
      sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      await _pumpHome(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            detents: const [_low, _page],
            sheetController: sheet,
            builder: _list,
          ),
        ),
      );
      expect(_rect(tester).top, 400);
      sheet.animateTo(_page);
      await tester.pumpAndSettle();
      expect(_rect(tester), _screen);
      expect(_topPadding(tester), _statusBar);
    });
  });

  // The recipe in the README.
  group('AnimatedSize in a sheet without detents', () {
    late ValueNotifier<int> count;

    Future<void> open(WidgetTester tester) async {
      count = ValueNotifier(2);
      addTearDown(count.dispose);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        builder: (_, controller) => Material(
          key: _sheet,
          child: AnimatedSize(
            duration: const Duration(milliseconds: 300),
            alignment: Alignment.topCenter,
            child: ValueListenableBuilder(
              valueListenable: count,
              builder: (_, count, __) => ListView.builder(
                controller: controller,
                shrinkWrap: true,
                itemExtent: 80,
                itemCount: count,
                itemBuilder: (_, index) => Text('Item $index'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_visible(tester), 160);
    }

    // Tells whether the size went from one to the other in small steps.
    Future<void> expectAnimated(WidgetTester tester, double to) async {
      final from = _visible(tester);
      var last = from;
      for (var i = 0; i < 25; i++) {
        await tester.pump(_frame);
        final step = (_visible(tester) - last) * (to - from).sign;
        expect(step, inInclusiveRange(-0.01, (to - from).abs() / 4));
        last = _visible(tester);
      }
      expect(last, moreOrLessEquals(to));
    }

    testWidgets(
      'animates as items come and go',
      (tester) async {
        await open(tester);
        count.value = 4;
        await expectAnimated(tester, 320);
        count.value = 2;
        await expectAnimated(tester, 160);
      },
      variant: _platforms,
    );

    testWidgets('stops at the largest size, and then scrolls', (tester) async {
      await open(tester);
      count.value = 30;
      await expectAnimated(tester, 540);
      await tester.drag(find.byKey(_sheet), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(_visible(tester), 540);
      expect(find.text('Item 0'), findsNothing);
    });

    testWidgets('grows during a drag', (tester) async {
      await open(tester);
      final gesture = await tester.startGesture(const Offset(400, 500));
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(0, 10));
        await tester.pump(_frame);
      }
      final before = _visible(tester);
      expect(before, lessThan(160));
      count.value = 4;
      await expectAnimated(tester, before + 160);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_visible(tester), 320);
    });
  });

  group('cutouts at the sides of the screen', () {
    Future<EdgeInsets Function()> open(
      WidgetTester tester, {
      DismissiblePageSide side = DismissiblePageSide.down,
      DismissibleSheetStyle style = const DismissibleSheetStyle(),
      List<DismissibleSheetDetent>? detents,
      DismissibleSheetController? sheet,
    }) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(844, 390)
        ..padding = const FakeViewPadding(left: 47, right: 47, bottom: 21);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: Text('Home')));
      tester.element(find.text('Home')).showDismissibleSheet<void>(
            side: side,
            style: style,
            detents: detents,
            sheetController: sheet,
            builder: (_, __) => const Material(
              child: SizedBox(key: _sheet, width: 2000, height: 100),
            ),
          );
      await tester.pumpAndSettle();
      return () => MediaQuery.paddingOf(tester.element(find.byKey(_sheet)));
    }

    testWidgets('are no padding for a sheet beside them', (tester) async {
      final padding = await open(tester);
      expect(tester.getRect(find.byKey(_sheet)).left, 102);
      expect(padding(), const EdgeInsets.only(bottom: 21));
    });

    testWidgets('are padding for a sheet that covers them', (tester) async {
      final padding = await open(
        tester,
        style: const DismissibleSheetStyle(maxWidth: double.infinity),
      );
      expect(padding(), const EdgeInsets.fromLTRB(47, 0, 47, 21));
    });

    testWidgets('are less padding with a margin', (tester) async {
      final padding = await open(
        tester,
        style: const DismissibleSheetStyle(
          maxWidth: double.infinity,
          margin: EdgeInsets.fromLTRB(20, 0, 60, 0),
        ),
      );
      expect(padding(), const EdgeInsets.fromLTRB(27, 0, 0, 21));
    });

    testWidgets('count at the edge of a side sheet only', (tester) async {
      final padding = await open(
        tester,
        side: DismissiblePageSide.end,
        style: const DismissibleSheetStyle(margin: EdgeInsets.only(bottom: 9)),
      );
      expect(padding(), const EdgeInsets.only(right: 47, bottom: 12));
    });

    testWidgets('become padding as a sheet becomes a page', (tester) async {
      const small = DismissibleSheetDetent.fraction(0.4);
      const page = DismissibleSheetDetent.fullPage();
      final sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      final padding =
          await open(tester, detents: const [small, page], sheet: sheet);
      expect(padding().left, 0);
      sheet.animateTo(page);
      await tester.pumpAndSettle();
      expect(padding().left, 47);
      expect(padding().right, 47);
    });
  });

  group('the edge color', () {
    const color = Color(0xFF00FF00);

    // Content that keeps its size, whatever height it gets.
    for (final (side, alignment, pull, spot) in [
      (
        DismissiblePageSide.down,
        Alignment.topCenter,
        const Offset(0, -20),
        const Offset(400, 598),
      ),
      (
        DismissiblePageSide.up,
        Alignment.bottomCenter,
        const Offset(0, 20),
        const Offset(400, 1),
      ),
      (
        DismissiblePageSide.end,
        Alignment.centerLeft,
        const Offset(-20, 0),
        const Offset(798, 300),
      ),
    ]) {
      testWidgets('fills the gap of a pulled sheet at ${side.name}',
          (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(800, 600);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const MaterialApp(home: Text('Home')));
        tester.element(find.text('Home')).showDismissibleSheet<void>(
              side: side,
              style: const DismissibleSheetStyle(edgeColor: color),
              builder: (_, __) => Align(
                alignment: alignment,
                widthFactor: 1,
                heightFactor: 1,
                child: const SizedBox(
                  key: _sheet,
                  width: 300,
                  height: 300,
                  child: ColoredBox(color: Color(0xFFFF0000)),
                ),
              ),
            );
        await tester.pumpAndSettle();
        Future<Color> pixel() async {
          final image = await tester.runAsync(
            () => captureImage(tester.element(find.byType(MaterialApp))),
          );
          final data = await tester.runAsync(image!.toByteData);
          final i = (spot.dy.toInt() * image.width + spot.dx.toInt()) * 4;
          image.dispose();
          return Color.fromARGB(
            data!.getUint8(i + 3),
            data.getUint8(i),
            data.getUint8(i + 1),
            data.getUint8(i + 2),
          );
        }

        expect(await pixel(), const Color(0xFFFF0000));
        final rest = tester.getRect(find.byKey(_sheet));
        final drag = await tester.startGesture(rest.center);
        for (var i = 0; i < 6; i++) {
          await drag.moveBy(pull);
          await tester.pump();
        }
        expect(tester.getRect(find.byKey(_sheet)), isNot(rest));
        expect(await pixel(), color);
        await drag.up();
        await tester.pumpAndSettle();
        expect(await pixel(), const Color(0xFFFF0000));
      });
    }
  });
}
