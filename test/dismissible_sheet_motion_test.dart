// Checks that a sheet never jumps. Every scenario runs with a frame for each
// millisecond and records where the sheet is. Moving fast is fine, but a single
// frame that moves much more than the ones around it is a jump, on any device.
import 'dart:math';

import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _half = DismissibleSheetDetent.fraction(0.5);
const _full = DismissibleSheetDetent.fraction(0.9);
const _all = [_low, _half, _full];

/// How much further than the frames next to it a frame may move, in logical
/// pixels, on top of twice as far. [Cubic] is only exact to 0.001, so on a long
/// way a curve advances by one or two of those steps.
const _jump = 1.5;

/// The fastest a sheet may move, in logical pixels per millisecond.
const _speed = 12.0;

/// How often the content of a sheet was built and laid out.
class _Work {
  int builds = 0;
  int layouts = 0;
}

class _Probe extends SingleChildRenderObjectWidget {
  const _Probe(this.work, {super.child});

  final _Work work;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderProbe(work);
}

class _RenderProbe extends RenderProxyBox {
  _RenderProbe(this.work);

  final _Work work;

  @override
  void performLayout() {
    work.layouts++;
    super.performLayout();
  }
}

/// Records one value for each frame.
class _Track {
  _Track(this.name, this.read, {this.scale = 1});

  final String name;
  final double Function() read;

  /// What turns the value into pixels, so that the same limits apply.
  final double scale;
  final List<double> values = [];

  void add() => values.add(read() * scale);

  static bool _isJump(double before, double step, double after) {
    if (step.abs() > _speed) return true;
    final limit = _jump + max(before.abs(), after.abs());
    return (step - before).abs() > limit && (step - after).abs() > limit;
  }

  List<String> get jumps {
    final steps = [
      0.0,
      for (var i = 1; i < values.length; i++) values[i] - values[i - 1],
      0.0,
    ];
    return [
      for (var i = 1; i < steps.length - 1; i++)
        if (_isJump(steps[i - 1], steps[i], steps[i + 1]))
          '$name jumps by ${steps[i].toStringAsFixed(1)} at $i ms, '
              'from ${values[i - 1].toStringAsFixed(1)}',
    ];
  }
}

class _Recorder {
  _Recorder(this.tester);

  final WidgetTester tester;
  final List<_Track> tracks = [];

  Future<void> frame() async {
    await tester.pump(const Duration(milliseconds: 1));
    for (final track in tracks) {
      track.add();
    }
  }

  Future<void> run(int milliseconds) async {
    for (var i = 0; i < milliseconds; i++) {
      await frame();
    }
  }

  /// Runs until nothing moves.
  Future<void> settle() async {
    for (var i = 0; i < 3000 && tester.binding.hasScheduledFrame; i++) {
      await frame();
    }
    expect(tester.binding.hasScheduledFrame, isFalse);
  }

  /// Moves a finger by [distance] at [speed] pixels per millisecond.
  Future<void> drag(TestGesture finger, double distance, {double speed = 1}) =>
      dragBy(finger, Offset(0, distance), speed: speed);

  Future<void> dragBy(
    TestGesture finger,
    Offset distance, {
    double speed = 1,
  }) async {
    final frames = (distance.distance / speed).round();
    for (var i = 0; i < frames; i++) {
      _time += const Duration(milliseconds: 1);
      await finger.moveBy(distance / frames.toDouble(), timeStamp: _time);
      await frame();
    }
  }

  Duration _time = Duration.zero;

  Future<void> lift(TestGesture finger) => finger.up(timeStamp: _time);

  void expectSmooth() {
    for (final track in tracks) {
      expect(track.values, isNotEmpty);
      expect(track.jumps, isEmpty, reason: track.name);
    }
  }
}

final _sheetFinder = find.byKey(_sheet);

/// How much of the sheet is on the screen, which is 800 x 600.
double _visible(WidgetTester tester) {
  if (_sheetFinder.evaluate().isEmpty) return 0;
  return (600 - tester.getTopLeft(_sheetFinder).dy).clamp(0, 600);
}

double _barrier(WidgetTester tester) =>
    tester
        .widgetList<ModalBarrier>(
          find.byType(ModalBarrier, skipOffstage: false),
        )
        .last
        .color
        ?.a ??
    0;

Widget _list(ScrollController? controller, [_Work? work]) {
  work?.builds++;
  final list = Material(
    key: _sheet,
    child: ListView.builder(
      controller: controller,
      itemExtent: 50,
      itemCount: 100,
      itemBuilder: (_, index) => Text('Item $index'),
    ),
  );
  return work == null ? list : _Probe(work, child: list);
}

Widget _plain(ScrollController? _, [_Work? work]) {
  work?.builds++;
  const content = Material(key: _sheet, child: SizedBox.expand());
  return work == null ? content : _Probe(work, child: content);
}

// Where a tap and a drag compete, a drag starts late.
Widget _button(ScrollController? _, [_Work? work]) {
  work?.builds++;
  final content = Material(
    key: _sheet,
    child: InkWell(onTap: () {}, child: const SizedBox.expand()),
  );
  return work == null ? content : _Probe(work, child: content);
}

final _contents = {'list': _list, 'plain': _plain, 'button': _button};

Future<BuildContext> _pumpHome(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Center(child: Text('Home')))),
  );
  return tester.element(find.text('Home'));
}

void main() {
  _Recorder record(WidgetTester tester, {bool barrier = false}) {
    final recorder = _Recorder(tester);
    recorder.tracks.add(_Track('sheet', () => _visible(tester)));
    if (barrier) {
      recorder.tracks.add(
        _Track('barrier', () => _barrier(tester), scale: 200),
      );
    }
    return recorder;
  }

  group('a modal sheet', () {
    for (final heroes in [false, true]) {
      testWidgets('opens and closes, with heroes: $heroes', (tester) async {
        final home = await _pumpHome(tester);
        final recorder = record(tester, barrier: true);
        await recorder.frame();
        home.showDismissibleSheet<void>(
          enableHeroes: heroes,
          style: const DismissibleSheetStyle(
            scaleBackground: true,
          ),
          builder: (_, c) => _list(c),
        );
        recorder.tracks.add(
          _Track('page behind', () => tester.getRect(find.text('Home')).top),
        );
        await recorder.settle();
        expect(_visible(tester), 540);
        Navigator.of(home).pop();
        await recorder.settle();
        expect(_visible(tester), 0);
        recorder.expectSmooth();
      });
    }

    testWidgets('turns around while it opens', (tester) async {
      final home = await _pumpHome(tester);
      final recorder = record(tester, barrier: true);
      home.showDismissibleSheet<void>(builder: (_, c) => _list(c));
      await recorder.run(100);
      Navigator.of(home).pop();
      await recorder.settle();
      recorder.expectSmooth();
    });

    // Until it is open, it could be the second tap of a double tap.
    for (final after in [270, 330, 1000]) {
      testWidgets('closes from a tap outside $after ms after it opened',
          (tester) async {
        final home = await _pumpHome(tester);
        final recorder = record(tester, barrier: true);
        home.showDismissibleSheet<void>(builder: (_, c) => _list(c));
        await recorder.run(after);
        await tester.tapAt(const Offset(400, 20));
        await recorder.settle();
        expect(_visible(tester), 0);
        recorder.expectSmooth();
      });
    }

    for (final MapEntry(key: name, value: content) in _contents.entries) {
      for (final (how, distance, speed, closes) in [
        ('slowly', 250.0, 0.3, true),
        ('with a fling', 150.0, 2.0, true),
        ('not far enough', 100.0, 0.2, false),
      ]) {
        testWidgets('is pulled down $how, $name', (tester) async {
          final home = await _pumpHome(tester);
          home.showDismissibleSheet<void>(builder: (_, c) => content(c));
          await tester.pumpAndSettle();
          final recorder = record(tester, barrier: true);
          await recorder.frame();
          final finger = await tester.startGesture(const Offset(400, 100));
          await recorder.drag(finger, distance, speed: speed);
          await recorder.lift(finger);
          await recorder.settle();
          expect(_visible(tester), closes ? 0 : 540);
          recorder.expectSmooth();
        });
      }

      if (content == _list) continue;
      testWidgets('is stretched, $name', (tester) async {
        final home = await _pumpHome(tester);
        home.showDismissibleSheet<void>(
          style: const DismissibleSheetStyle(
            maxExtentFactor: 0.6,
          ),
          builder: (_, c) => content(c),
        );
        await tester.pumpAndSettle();
        final recorder = record(tester);
        await recorder.frame();
        final finger = await tester.startGesture(const Offset(400, 260));
        await recorder.drag(finger, -150);
        expect(_visible(tester), greaterThan(380));
        await recorder.lift(finger);
        await recorder.settle();
        expect(_visible(tester), 360);
        recorder.expectSmooth();
      });
    }

    testWidgets('follows the back gesture', (tester) async {
      Future<void> send(String method, [double progress = 0]) =>
          tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            'flutter/backgesture',
            const StandardMethodCodec().encodeMethodCall(
              MethodCall(
                method,
                method.endsWith('BackGesture') &&
                        !method.startsWith('co') &&
                        !method.startsWith('ca')
                    ? {
                        'touchOffset': [5.0, 300.0],
                        'progress': progress,
                        'swipeEdge': 0,
                      }
                    : null,
              ),
            ),
            (_) {},
          );
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(builder: (_, c) => _list(c));
      await tester.pumpAndSettle();
      final recorder = record(tester, barrier: true);
      await recorder.frame();
      for (final commit in [false, true]) {
        await send('startBackGesture');
        for (var i = 1; i <= 200; i++) {
          await send('updateBackGestureProgress', i / 200);
          await recorder.frame();
        }
        await send(commit ? 'commitBackGesture' : 'cancelBackGesture');
        await recorder.settle();
      }
      expect(_visible(tester), 0);
      recorder.expectSmooth();
    });

    testWidgets('follows the keyboard', (tester) async {
      addTearDown(tester.view.reset);
      final home = await _pumpHome(tester);
      home.showDismissibleSheet<void>(
        builder: (_, __) => const Material(
          key: _sheet,
          child: Padding(
            padding: EdgeInsets.only(bottom: 100),
            child: TextField(autofocus: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final recorder = record(tester);
      await recorder.frame();
      Future<void> keyboard(double from, double to) async {
        for (var i = 1; i <= 200; i++) {
          tester.view.viewInsets = FakeViewPadding(
            bottom: 3 * (from + (to - from) * Curves.ease.transform(i / 200)),
          );
          await recorder.frame();
        }
      }

      await keyboard(0, 250);
      await keyboard(250, 0);
      await recorder.settle();
      recorder.expectSmooth();
    });
  });

  group('a sheet with detents', () {
    late DismissibleSheetController controller;
    late _Work work;

    Future<_Recorder> open(
      WidgetTester tester,
      Widget Function(ScrollController?, [_Work?]) content, {
      DismissibleSheetDetent initial = _low,
      VoidCallback? onDismissed,
    }) async {
      controller = DismissibleSheetController();
      addTearDown(controller.dispose);
      work = _Work();
      await tester.pumpWidget(
        MaterialApp(
          home: DismissibleSheet(
            sheetController: controller,
            detents: _all,
            initialDetent: initial,
            onDismissed: onDismissed,
            builder: (_, c) => content(c, work),
          ),
        ),
      );
      await tester.pumpAndSettle();
      work
        ..builds = 0
        ..layouts = 0;
      final recorder = record(tester);
      await recorder.frame();
      return recorder;
    }

    // Moving a sheet only paints it elsewhere.
    void expectNoWork() {
      expect(work.builds, 0, reason: 'the content was built again');
      expect(work.layouts, 0, reason: 'the content was laid out again');
    }

    for (final MapEntry(key: name, value: content) in _contents.entries) {
      for (final (how, distance, speed, extent) in [
        ('slowly up', -120.0, 0.2, 300.0),
        ('with a fling up', -80.0, 1.5, 300.0),
        ('far with a fling up', -250.0, 2.0, 540.0),
        ('below its smallest', 100.0, 0.3, 200.0),
      ]) {
        testWidgets('is dragged $how, $name', (tester) async {
          final recorder = await open(tester, content);
          final finger = await tester.startGesture(const Offset(400, 450));
          await recorder.drag(finger, distance, speed: speed);
          await recorder.lift(finger);
          await recorder.settle();
          expect(_visible(tester), extent);
          recorder.expectSmooth();
          expectNoWork();
        });
      }

      testWidgets('is caught while it moves, $name', (tester) async {
        final recorder = await open(tester, content);
        controller.animateTo(_full);
        await recorder.run(80);
        final finger = await tester.startGesture(const Offset(400, 500));
        await recorder.drag(finger, 60, speed: 0.5);
        await recorder.drag(finger, -60, speed: 0.5);
        await recorder.lift(finger);
        await recorder.settle();
        recorder.expectSmooth();
        expectNoWork();
      });
    }

    testWidgets('moves by code, also when it turns around', (tester) async {
      final recorder = await open(tester, _list);
      controller.animateTo(_full);
      await recorder.settle();
      controller.animateTo(_low);
      await recorder.run(80);
      controller.animateTo(_half);
      await recorder.settle();
      expect(_visible(tester), 300);
      recorder.expectSmooth();
      expectNoWork();
    });

    testWidgets('hands a drag over to its list and back', (tester) async {
      final recorder = await open(tester, _list, initial: _half);
      final position =
          tester.state<ScrollableState>(find.byType(Scrollable)).position;
      // Where the finger holds the content: neither the hand-over nor the way
      // back may lose or add a pixel.
      recorder.tracks.add(
        _Track('content', () => _visible(tester) + position.pixels),
      );
      final finger = await tester.startGesture(const Offset(400, 550));
      await recorder.drag(finger, -400);
      expect(_visible(tester), 540);
      expect(position.pixels, greaterThan(100));
      await recorder.drag(finger, 300);
      await recorder.lift(finger);
      await recorder.settle();
      recorder.expectSmooth();
    });

    testWidgets('gives way to the keyboard', (tester) async {
      addTearDown(tester.view.reset);
      final recorder = await open(
        tester,
        (_, [__]) => const Material(
          key: _sheet,
          child: Align(alignment: Alignment.topCenter, child: TextField()),
        ),
      );
      await tester.showKeyboard(find.byType(TextField));
      Future<void> keyboard(double from, double to) async {
        for (var i = 1; i <= 200; i++) {
          tester.view.viewInsets = FakeViewPadding(
            bottom: 3 * (from + (to - from) * Curves.ease.transform(i / 200)),
          );
          await recorder.frame();
        }
        await recorder.settle();
      }

      await keyboard(0, 250);
      expect(_visible(tester), 600);
      await keyboard(250, 0);
      expect(_visible(tester), 200);
      recorder.expectSmooth();
    });
  });
}
