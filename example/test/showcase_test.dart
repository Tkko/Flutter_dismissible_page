import 'package:dismissible_page_example/demo/pages/demo_home.dart';
import 'package:dismissible_page_example/demo/showcase/maps.dart';
import 'package:dismissible_page_example/demo/showcase/music_player.dart';
import 'package:dismissible_page_example/demo/showcase/photos.dart';
import 'package:dismissible_page_example/demo/showcase/share_sheet.dart';
import 'package:dismissible_page_example/demo/showcase/short_video.dart';
import 'package:dismissible_page_example/demo/showcase/showcase_home.dart';
import 'package:dismissible_page_example/demo/showcase/stories.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _screen = Size(390, 844);

void main() {
  Future<void> pumpApp(WidgetTester tester, Widget home) async {
    tester.view
      ..physicalSize = _screen
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: home));
    await tester.pump(const Duration(milliseconds: 100));
  }

  // A story and a video never settle.
  Future<void> run(WidgetTester tester, int ms) async {
    for (var i = 0; i < ms ~/ 16; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> drag(WidgetTester tester, Offset from, Offset by) async {
    final finger = await tester.startGesture(from);
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(by / 20);
      await run(tester, 16);
    }
    await finger.up();
    await run(tester, 900);
  }

  Future<void> pinch(WidgetTester tester, {required bool out}) async {
    final step = out ? const Offset(3, -5) : const Offset(-3, 5);
    final reach = out ? const Offset(15, -30) : const Offset(95, -150);
    final first = await tester.startGesture(_center + reach, pointer: 11);
    final second = await tester.startGesture(_center - reach, pointer: 12);
    for (var i = 0; i < 24; i++) {
      await first.moveBy(step);
      await second.moveBy(-step);
      await run(tester, 16);
    }
    await first.up();
    await second.up();
    await run(tester, 500);
  }

  for (final showcase in Showcase.values) {
    testWidgets('${showcase.title} opens from the home page', (tester) async {
      await pumpApp(tester, const DemoHome());
      await tester.scrollUntilVisible(
        find.text(showcase.title),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.tap(find.text(showcase.title));
      await run(tester, 900);
      expect(find.byType(DemoHome).hitTestable(), findsNothing);
      expect(tester.takeException(), isNull);
      // Stops what repeats.
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the map stays usable around its sheet', (tester) async {
    await pumpApp(tester, const MapsPage());
    await run(tester, 600);
    final search = find.text('Search the city');
    final rest = tester.getTopLeft(search).dy;

    await drag(tester, Offset(200, rest), const Offset(0, -400));
    expect(tester.getTopLeft(search).dy, lessThan(60));
    await drag(tester, const Offset(200, 60), const Offset(0, 400));
    expect(tester.getTopLeft(search).dy, moreOrLessEquals(rest, epsilon: 1));

    Offset pin() => tester.getCenter(find.byIcon(Icons.museum_rounded).first);
    final before = pin();
    await drag(tester, const Offset(200, 200), const Offset(60, 80));
    expect(pin().dy, greaterThan(before.dy + 40));
    // It makes room for the map meanwhile.
    final peek = tester.getTopLeft(search).dy;
    expect(peek, greaterThan(rest + 200));
    await drag(tester, Offset(200, peek), const Offset(0, -260));

    await tester.tap(find.text('Riverside Park').hitTestable().first);
    await run(tester, 900);
    expect(find.byTooltip('Close place'), findsOneWidget);
    await tester.tap(find.byTooltip('Close place'));
    await run(tester, 900);
    expect(find.byTooltip('Close place'), findsNothing);
  });

  testWidgets('the video makes room for the comments, and takes it back',
      (tester) async {
    await pumpApp(tester, const ShortVideoPage());
    double height() => tester.getSize(find.byType(PageView)).height;
    double shownHeight() => tester.getRect(find.byType(PageView)).height;
    expect(shownHeight(), height());

    await tester.tap(find.byTooltip('Comments').first);
    await run(tester, 900);
    final top = tester.getTopLeft(find.byType(CommentsSheet)).dy;
    expect(tester.getRect(find.byType(PageView)).bottom, lessThan(top));

    final small = shownHeight();
    final finger = await tester.startGesture(Offset(200, top + 100));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, 20));
      await run(tester, 16);
    }
    expect(shownHeight(), greaterThan(small + 100));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, 30));
      await run(tester, 16);
    }
    await finger.up();
    await run(tester, 900);
    expect(find.byType(CommentsSheet), findsNothing);
    expect(shownHeight(), height());
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a comment is added to the top', (tester) async {
    await pumpApp(tester, const ShortVideoPage());
    await tester.tap(find.byTooltip('Comments').first);
    await run(tester, 900);
    await tester.enterText(find.byType(TextField), 'Beautiful');
    await tester.tap(find.byTooltip('Send'));
    await run(tester, 300);
    expect(
      find.descendant(
        of: find.byType(ListView),
        matching: find.text('Beautiful'),
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the mini player opens by a drag, and closes with back',
      (tester) async {
    await pumpApp(tester, const MusicPage());
    final close = find.byTooltip('Close player');
    expect(close.hitTestable(), findsNothing);

    await drag(tester, const Offset(200, 745), const Offset(0, -560));
    expect(close.hitTestable(), findsOneWidget);

    await tester.tap(find.byTooltip('Up next'));
    await run(tester, 900);
    expect(find.byTooltip('Close'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await run(tester, 900);
    expect(find.byTooltip('Close'), findsNothing);

    await tester.binding.handlePopRoute();
    await run(tester, 900);
    expect(close.hitTestable(), findsNothing);
    expect(find.byType(MusicPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a screen reader can open a story', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: StoriesRow())),
    );
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Stories of Nina'),
      ),
      isSemantics(isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('stories turn to the next author, and leave by a drag',
      (tester) async {
    await pumpApp(tester, const DemoHome());
    await tester.tap(find.text('Nina'));
    await run(tester, 700);
    expect(find.byType(StoriesPage), findsOneWidget);

    await drag(tester, const Offset(340, 430), const Offset(-280, 0));
    expect(find.textContaining('Luka  ·').hitTestable(), findsOneWidget);

    await drag(tester, const Offset(200, 330), const Offset(0, 320));
    expect(find.byType(StoriesPage), findsNothing);
  });

  group('a story', () {
    Future<void> open(WidgetTester tester) async {
      await pumpApp(tester, const StoriesPage(initialAuthor: 0));
      await run(tester, 300);
    }

    // The bar of a photo of the first author.
    double? progress(WidgetTester tester, int photo) => tester
        .widgetList<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        )
        .elementAt(photo)
        .value;

    testWidgets('stays after it was held, and goes on after a tap',
        (tester) async {
      await open(tester);
      final hold = await tester.startGesture(const Offset(330, 420));
      await run(tester, 3000);
      await hold.up(timeStamp: const Duration(seconds: 3));
      await run(tester, 100);
      expect(progress(tester, 0), lessThan(1));

      final tap = await tester.startGesture(const Offset(330, 420));
      await tap.up(timeStamp: const Duration(milliseconds: 90));
      await run(tester, 100);
      expect(progress(tester, 0), 1);
      expect(progress(tester, 1), lessThan(0.1));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('can still be dragged away after it was held', (tester) async {
      await pumpApp(tester, const DemoHome());
      await tester.tap(find.text('Nina'));
      await run(tester, 700);
      final finger = await tester.startGesture(const Offset(200, 330));
      await run(tester, 1000);
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(0, 16));
        await run(tester, 16);
      }
      await finger.up(timeStamp: const Duration(milliseconds: 1400));
      await run(tester, 900);
      expect(find.byType(StoriesPage), findsNothing);
    });

    testWidgets('goes on after the turn to the next author was stopped',
        (tester) async {
      await open(tester);
      for (var photo = 0; photo < 2; photo++) {
        await tester.tapAt(const Offset(330, 420));
        await run(tester, 50);
      }
      final luka = find.textContaining('Luka  ·');
      // Until the turn has just started.
      for (var i = 0; i < 400 && luka.evaluate().isEmpty; i++) {
        await run(tester, 16);
      }
      expect(luka, findsOneWidget);
      await run(tester, 50);
      await tester.tapAt(const Offset(200, 420));
      await run(tester, 900);
      expect(find.textContaining('Nina  ·').hitTestable(), findsOneWidget);

      await run(tester, 5500);
      expect(luka.hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('a track can be played again from its end', (tester) async {
    await pumpApp(tester, const MusicPage());
    await drag(tester, const Offset(200, 745), const Offset(0, -560));
    expect(find.byTooltip('Pause').hitTestable(), findsOneWidget);

    final slider = tester.getRect(find.byType(Slider));
    await tester.tapAt(slider.centerRight - const Offset(1, 0));
    await run(tester, 1500);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1);
    expect(find.byTooltip('Pause').hitTestable(), findsNothing);

    await tester.tap(find.byTooltip('Play').hitTestable().last);
    await run(tester, 500);
    expect(
      tester.widget<Slider>(find.byType(Slider)).value,
      inExclusiveRange(0, 0.1),
    );
    expect(find.byTooltip('Pause').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  group('the photo viewer', () {
    testWidgets('hides the open photo, also right after another one',
        (tester) async {
      await pumpApp(tester, const PhotoGalleryPage());
      await tester.tapAt(const Offset(195, 180));
      await run(tester, 700);
      Navigator.of(tester.element(find.byType(PhotoViewerPage))).pop();
      await run(tester, 100);
      await tester.tapAt(const Offset(60, 180));
      await run(tester, 900);
      expect(find.byType(PhotoViewerPage), findsOneWidget);
      final hidden = tester
          .widgetList<Opacity>(
            find.descendant(
              of: find.byType(GridView, skipOffstage: false),
              matching: find.byType(Opacity, skipOffstage: false),
              skipOffstage: false,
            ),
          )
          .where((widget) => widget.opacity == 0);
      expect(hidden, hasLength(1));
    });

    double scale(WidgetTester tester) => tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!
        .value
        .getMaxScaleOnAxis();

    testWidgets('is dragged away in both vertical directions', (tester) async {
      await pumpApp(tester, const PhotoGalleryPage());
      for (final by in const [Offset(0, 300), Offset(0, -300)]) {
        await tester.tapAt(const Offset(195, 180));
        await run(tester, 700);
        expect(find.byType(PhotoViewerPage), findsOneWidget);
        await drag(tester, _center, by);
        expect(find.byType(PhotoViewerPage), findsNothing);
      }
    });

    testWidgets('keeps the drags of a zoomed photo', (tester) async {
      await pumpApp(tester, const PhotoViewerPage(initialIndex: 0));
      await pinch(tester, out: true);
      expect(scale(tester), greaterThan(2));

      await drag(tester, _center, const Offset(-250, 0));
      expect(find.text('Rowing out'), findsOneWidget);
      await drag(tester, _center, const Offset(0, 250));
      final page = tester.getRect(find.byType(PageView));
      expect(page, Offset.zero & _screen);

      await pinch(tester, out: false);
      await pinch(tester, out: false);
      expect(scale(tester), 1);
      await drag(tester, _center, const Offset(-250, 0));
      expect(find.text('Biscuit'), findsOneWidget);
    });

    testWidgets('shows a photo in the grid again after it was left',
        (tester) async {
      await pumpApp(tester, const PhotoGalleryPage());
      await tester.tapAt(const Offset(195, 180));
      await run(tester, 700);
      await drag(tester, const Offset(320, 430), const Offset(-250, 0));
      await drag(tester, _center, const Offset(0, 300));
      expect(find.byType(PhotoViewerPage), findsNothing);
      final hidden = tester
          .widgetList<Opacity>(find.byType(Opacity))
          .where((widget) => widget.opacity == 0);
      expect(hidden, isEmpty);
    });
  });

  testWidgets('a sheet on a sheet closes both with its answer', (tester) async {
    await pumpApp(tester, const ArticlePage());
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    expect(find.text('Send to'), findsOneWidget);

    await drag(tester, const Offset(200, 300), const Offset(0, 420));
    expect(find.text('Send to'), findsNothing);
    expect(find.text('Copy link'), findsOneWidget);

    await tester.tap(find.text('Mail'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Luka Beridze').hitTestable().first);
    await run(tester, 900);
    expect(find.text('Copy link'), findsNothing);
    expect(find.text('Sent to Luka Beridze'), findsOneWidget);
  });
}

final _center = _screen.center(Offset.zero);
