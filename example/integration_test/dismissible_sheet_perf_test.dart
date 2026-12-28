// Measures the frames of sheets on a real screen, in profile mode. Run it with
// scripts/run_perf_benchmarks.sh.
//
// Frames come from the device here, not from `pump`, so animations and drags
// run as they do in an app. That a sheet never jumps is checked without a
// device, in test/dismissible_sheet_motion_test.dart of the package.
import 'dart:developer';
import 'dart:math';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// How often each scenario is measured, after a first run that is reported on
/// its own. Jank fails the driver if it is in all of them, so a stall of the
/// machine does not.
const _runs = 5;

const _low = DismissibleSheetDetent.fraction(0.3);
const _half = DismissibleSheetDetent.fraction(0.5);
const _full = DismissibleSheetDetent.fraction(0.9);

class _Benchmark {
  _Benchmark(this.binding, this.tester);

  final IntegrationTestWidgetsFlutterBinding binding;
  final WidgetTester tester;

  // When each part of a scenario started, to tell where a frame is missing.
  final _parts = <(int, String)>[];

  Size get screen => tester.view.physicalSize / tester.view.devicePixelRatio;

  /// A point on the screen, both from 0 to 1.
  Offset at(double x, double y) => Offset(screen.width * x, screen.height * y);

  /// Waits until nothing moves.
  ///
  /// An app that is not visible, such as right after its start, draws nothing
  /// and schedules no frames either.
  Future<void> settle() async {
    _parts.add((Timeline.now, 'settle'));
    final clock = Stopwatch()..start();
    do {
      await tester.pump(const Duration(milliseconds: 16));
      if (clock.elapsed > const Duration(seconds: 10)) {
        fail(
          binding.framesEnabled
              ? 'The animation does not end.'
              : 'The app is not visible.',
        );
      }
    } while (binding.hasScheduledFrame || !binding.framesEnabled);
  }

  /// Drags at an even speed by [by], as a fraction of the screen.
  ///
  /// The finger waits while the machine stalls. Otherwise a stall would turn a
  /// fling into another gesture, which may end elsewhere.
  Future<void> drag(Offset from, Offset by, Duration duration) async {
    final distance = by.scale(screen.width, screen.height);
    _parts.add((Timeline.now, 'drag'));
    final gesture = await tester.startGesture(from);
    final clock = Stopwatch()..start();
    var last = Duration.zero;
    var time = Duration.zero;
    while (time < duration) {
      await tester.pump(const Duration(milliseconds: 4));
      final now = clock.elapsed;
      time += Duration(
        microseconds: min((now - last).inMicroseconds, 16000),
      );
      last = now;
      final part = min(1.0, time.inMicroseconds / duration.inMicroseconds);
      await gesture.moveTo(from + distance * part, timeStamp: time);
    }
    await gesture.up(timeStamp: time);
  }

  /// Measures [action] and adds it to the report as [name].
  ///
  /// Building a list takes longer than a frame on some phones, also in Flutter's
  /// own bottom sheet. With [buildsContent], one frame may do that: the first,
  /// when the sheet is still off the screen.
  Future<void> measure(
    String name,
    Future<void> Function() action, {
    Future<void> Function()? before,
    bool buildsContent = false,
  }) async {
    final timings = <FrameTiming>[];
    void collect(List<FrameTiming> frames) => timings.addAll(frames);
    binding.addTimingsCallback(collect);
    final spans = <(int, int)>[];
    for (var run = 0; run <= _runs; run++) {
      await before?.call();
      await settle();
      final start = Timeline.now;
      await action();
      await settle();
      spans.add((start, Timeline.now));
    }
    // The engine reports frames in batches.
    await tester.pump(const Duration(seconds: 2));
    binding.removeTimingsCallback(collect);

    final refreshRate = tester.view.display.refreshRate;
    final rate = refreshRate > 0 ? refreshRate : 60.0;
    final runs = [
      for (final (start, end) in spans)
        [
          for (final timing in timings)
            if (timing.timestampInMicroseconds(FramePhase.buildStart)
                case final time when time >= start && time <= end)
              timing,
        ],
    ];
    final results = [for (final frames in runs) _summarize(frames, rate)];
    (binding.reportData ??= {})[name] = {
      'is_debug': kDebugMode,
      'refresh_rate': refreshRate,
      'content_build_count': buildsContent ? 1 : 0,
      'first_run': results.first,
      'runs': results.sublist(1),
      'gaps': [for (final frames in runs.skip(1)) _gaps(frames, rate)],
    };
  }

  /// Where frames are missing in a run, and what was going on: a gap without a
  /// slow frame before it, or a wait after it, does not come from the sheet.
  List<Map<String, dynamic>> _gaps(List<FrameTiming> frames, double rate) {
    int time(FrameTiming frame) =>
        frame.timestampInMicroseconds(FramePhase.vsyncStart);
    return [
      for (var i = 1; i < frames.length; i++)
        if (time(frames[i]) - time(frames[i - 1]) case final gap
            when (gap * rate / 1e6).round() > 1)
          {
            'part': _parts.lastWhere((part) => part.$1 <= time(frames[i])).$2,
            'frame': i,
            'gap_ms': gap / 1000,
            'build_before_ms': frames[i - 1].buildDuration.inMicroseconds / 1e3,
            'raster_before_ms':
                frames[i - 1].rasterDuration.inMicroseconds / 1e3,
            'wait_after_ms': frames[i].vsyncOverhead.inMicroseconds / 1e3,
          },
    ];
  }

  Map<String, dynamic> _summarize(
    List<FrameTiming> frames,
    double refreshRate,
  ) {
    expect(
      frames,
      isNotEmpty,
      reason: 'No frame was drawn. Is the app visible?',
    );
    final summary = FrameTimingSummarizer(frames).summary;
    // Frames follow each other without a pause during a run, so a longer gap
    // means that the screen showed the same frame twice.
    final interval = 1e6 / refreshRate;
    var dropped = 0;
    for (var i = 1; i < frames.length; i++) {
      int time(FrameTiming frame) =>
          frame.timestampInMicroseconds(FramePhase.vsyncStart);
      final gap = time(frames[i]) - time(frames[i - 1]);
      dropped += max(0, (gap / interval).round() - 1);
    }
    return {
      for (final key in const [
        'frame_count',
        'average_frame_build_time_millis',
        '90th_percentile_frame_build_time_millis',
        'worst_frame_build_time_millis',
        'missed_frame_build_budget_count',
        'average_frame_rasterizer_time_millis',
        '90th_percentile_frame_rasterizer_time_millis',
        'worst_frame_rasterizer_time_millis',
        'missed_frame_rasterizer_budget_count',
      ])
        key: summary[key],
      'dropped_frame_count': dropped,
    };
  }
}

/// A busy page, so that what is behind a sheet costs something as well.
class _Page extends StatelessWidget {
  const _Page({this.sheet});

  final Widget? sheet;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Gallery'),
          actions: const [_Dot(size: 32), SizedBox(width: 16)],
        ),
        body: Stack(
          children: [
            GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 180,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemBuilder: (_, index) => DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: [
                      Colors.primaries[index % Colors.primaries.length],
                      Colors.primaries[(index + 3) % Colors.primaries.length],
                    ],
                  ),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 8),
                  ],
                ),
                child: Center(child: Text('Photo $index')),
              ),
            ),
            if (sheet != null) sheet!,
          ],
        ),
      );
}

class _Dot extends StatelessWidget {
  const _Dot({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: const Hero(
          tag: 'dot',
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.teal,
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
}

/// A header with a button, and a list.
class _Content extends StatelessWidget {
  const _Content({this.controller, this.leading});

  final ScrollController? controller;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        child: Column(
          children: [
            ListTile(
              leading: leading,
              title: const Text('Comments'),
              trailing: IconButton(
                onPressed: () {},
                icon: const Icon(Icons.close),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: controller,
                itemCount: 80,
                itemBuilder: (_, index) => ListTile(
                  leading: CircleAvatar(child: Text('$index')),
                  title: Text('Person $index'),
                  subtitle: const Text('A comment that takes up some space'),
                  trailing: const Icon(Icons.favorite_border, size: 16),
                ),
              ),
            ),
          ],
        ),
      );
}

const _slow = Duration(milliseconds: 600);
const _quick = Duration(milliseconds: 150);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.benchmarkLive;

  Future<(_Benchmark, BuildContext)> pump(
    WidgetTester tester, {
    Widget? sheet,
    TransitionBuilder? builder,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        // Another key for each scenario, so that nothing is left of the last.
        key: UniqueKey(),
        debugShowCheckedModeBanner: false,
        builder: builder,
        home: _Page(sheet: sheet),
      ),
    );
    final benchmark = _Benchmark(binding, tester);
    do {
      await benchmark.settle();
    } while (find.text('Gallery').evaluate().isEmpty);
    return (benchmark, tester.element(find.text('Gallery')));
  }

  void close(BuildContext page) => Navigator.of(page).pop();

  group('modal sheet', () {
    // What the sheet itself costs.
    testWidgets('opens and closes without content', (tester) async {
      final (benchmark, page) = await pump(tester);
      await benchmark.measure('sheet_open_close_empty', () async {
        page.showDismissibleSheet<void>(
          builder: (_, __) => const ColoredBox(
            color: Colors.white,
            child: SizedBox(width: 640, height: 400),
          ),
        );
        await benchmark.settle();
        close(page);
      });
    });

    testWidgets('opens and closes', (tester) async {
      final (benchmark, page) = await pump(tester);
      await benchmark.measure('sheet_open_close', buildsContent: true,
          () async {
        page.showDismissibleSheet<void>(
          builder: (_, controller) => _Content(controller: controller),
        );
        await benchmark.settle();
        close(page);
      });
    });

    testWidgets('is flung away by its list', (tester) async {
      final (benchmark, page) = await pump(tester);
      await benchmark.measure(
        'sheet_list_fling_dismiss',
        before: () async {
          page.showDismissibleSheet<void>(
            builder: (_, controller) => _Content(controller: controller),
          );
        },
        () => benchmark.drag(
          benchmark.at(0.5, 0.4),
          const Offset(0, 0.4),
          _quick,
        ),
      );
      expect(find.byType(_Content), findsNothing);
    });

    testWidgets('has a scaled page behind it', (tester) async {
      final (benchmark, page) = await pump(tester);
      await benchmark.measure('sheet_scaled_background', buildsContent: true,
          () async {
        page.showDismissibleSheet<void>(
          style: const DismissibleSheetStyle(
            scaleBackground: true,
          ),
          builder: (_, controller) => _Content(controller: controller),
        );
        await benchmark.settle();
        await benchmark.drag(
          benchmark.at(0.5, 0.4),
          const Offset(0, 0.2),
          _slow,
        );
        await benchmark.settle();
        close(page);
      });
    });

    testWidgets('floats over a blur', (tester) async {
      final (benchmark, page) = await pump(tester);
      await benchmark.measure('sheet_floating_blur', buildsContent: true,
          () async {
        page.showDismissibleSheet<void>(
          style: DismissibleSheetStyle(
            maxExtentFactor: 0.6,
            margin: const EdgeInsets.all(12),
            borderRadius: BorderRadius.circular(28),
            barrierBlur: 8,
          ),
          builder: (_, controller) => _Content(controller: controller),
        );
        await benchmark.settle();
        await benchmark.drag(
          benchmark.at(0.5, 0.6),
          const Offset(0, 0.12),
          _slow,
        );
        await benchmark.settle();
        close(page);
      });
    });

    testWidgets('has a hero', (tester) async {
      final (benchmark, page) = await pump(tester);
      await benchmark.measure('sheet_hero', buildsContent: true, () async {
        page.showDismissibleSheet<void>(
          enableHeroes: true,
          builder: (_, controller) => _Content(
            controller: controller,
            leading: const _Dot(size: 48),
          ),
        );
        await benchmark.settle();
        close(page);
      });
    });

    testWidgets('comes from the side', (tester) async {
      final (benchmark, page) = await pump(tester);
      await benchmark.measure('sheet_side', buildsContent: true, () async {
        page.showDismissibleSheet<void>(
          side: DismissiblePageSide.end,
          style: const DismissibleSheetStyle(
            maxExtentFactor: 0.7,
            maxWidth: 400,
          ),
          builder: (_, controller) => _Content(controller: controller),
        );
        await benchmark.settle();
        await benchmark.drag(
          benchmark.at(0.8, 0.5),
          const Offset(0.1, 0),
          _slow,
        );
        await benchmark.settle();
        close(page);
      });
    });

    // Laid out again with every frame.
    testWidgets('is stretched', (tester) async {
      final (benchmark, page) = await pump(tester);
      page.showDismissibleSheet<void>(
        style: const DismissibleSheetStyle(
          maxExtentFactor: 0.6,
        ),
        builder: (_, controller) => _Content(controller: controller),
      );
      await benchmark.settle();
      final header = tester.getCenter(find.text('Comments'));
      await benchmark.measure(
        'sheet_stretch',
        () => benchmark.drag(header, const Offset(0, -0.25), _slow),
      );
    });

    // Laid out again with every frame.
    testWidgets('follows the keyboard', (tester) async {
      final keyboard = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 250),
      );
      addTearDown(keyboard.dispose);
      final (benchmark, page) = await pump(
        tester,
        builder: (context, child) => AnimatedBuilder(
          animation: keyboard,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              viewInsets: EdgeInsets.only(bottom: 250 * keyboard.value),
            ),
            child: child!,
          ),
          child: child,
        ),
      );
      page.showDismissibleSheet<void>(
        style: const DismissibleSheetStyle(edgeColor: Colors.white),
        builder: (_, controller) => _Content(controller: controller),
      );
      await benchmark.settle();
      await benchmark.measure('sheet_keyboard', () async {
        keyboard.forward();
        await benchmark.settle();
        keyboard.reverse();
      });
    });
  });

  group('sheet with detents over a live page', () {
    late DismissibleSheetController sheet;

    Future<_Benchmark> pumpSheet(WidgetTester tester) async {
      sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);
      final (benchmark, _) = await pump(
        tester,
        sheet: DismissibleSheet(
          sheetController: sheet,
          detents: const [_low, _half, _full],
          builder: (_, controller) => _Content(controller: controller),
        ),
      );
      return benchmark;
    }

    testWidgets('is dragged open, scrolled and dragged back', (tester) async {
      final benchmark = await pumpSheet(tester);
      await benchmark.measure('sheet_detents_drag', () async {
        // Further than the sheet, so that the list takes over on the way.
        await benchmark.drag(
          benchmark.at(0.5, 0.95),
          const Offset(0, -0.85),
          _slow,
        );
        await benchmark.settle();
        tester
            .state<ScrollableState>(
              find.descendant(
                of: find.byType(_Content),
                matching: find.byType(Scrollable),
              ),
            )
            .position
            .jumpTo(0);
        await benchmark.drag(
          benchmark.at(0.5, 0.3),
          const Offset(0, 0.55),
          _slow,
        );
        await benchmark.settle();
        sheet.animateTo(_low);
      });
    });

    testWidgets('snaps from code', (tester) async {
      final benchmark = await pumpSheet(tester);
      await benchmark.measure('sheet_detents_snap', () async {
        for (final detent in [_full, _half, _low]) {
          sheet.animateTo(detent);
          await benchmark.settle();
        }
      });
    });
  });
}
