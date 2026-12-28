// Renders the recordings of the README, frame by frame and without a device:
//
//   ../scripts/record_demos.sh [name...]
//
// A test clock moves between two frames, so that they never drop one.
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:dismissible_page_example/demo/demo.dart';
import 'package:dismissible_page_example/demo/scenarios/demo_data.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _size = Size(390, 844);
const _pixelRatio = 1.5;
const _framesPerSecond = 30;

// Two steps of the clock for each frame, as a phone with 60 Hz would do it.
const _step = Duration(microseconds: 1000000 ~/ 60);

final _output = Platform.environment['RECORD_OUTPUT']!;
final _only = (Platform.environment['RECORD_ONLY'] ?? '')
    .split(' ')
    .where((name) => name.isNotEmpty)
    .toSet();

typedef Scene = Future<void> Function(Recorder recorder);

final _scenes = <String, Scene>{
  'maps': _maps,
  'video': _video,
  'music': _music,
  'stories': _stories,
  'photos': _photos,
  'today': _today,
  'share': _share,
};

void main() {
  setUpAll(_loadFonts);

  for (final MapEntry(key: name, value: scene) in _scenes.entries) {
    testWidgets(
      name,
      (tester) async {
        tester.view
          ..physicalSize = _size * _pixelRatio
          ..devicePixelRatio = _pixelRatio
          ..padding = _padding
          ..viewPadding = _padding;
        addTearDown(tester.view.reset);
        // As on a phone, without the shadows that tests draw as outlines.
        debugDisableShadows = false;
        final recorder = Recorder._(tester, name);
        try {
          await recorder._start();
          await scene(recorder);
          await recorder._finish();
        } finally {
          debugDisableShadows = true;
        }
      },
      skip: _only.isNotEmpty && !_only.contains(name),
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }
}

Future<void> _maps(Recorder r) async {
  await r.open('Maps');
  await r.hold(500);
  await r.drag(const Offset(200, 480), const Offset(210, 120), ms: 550);
  await r.hold(500);
  await r.drag(const Offset(220, 620), const Offset(215, 330), ms: 380);
  await r.hold(500);
  // Back to the top of the list, and then the sheet itself.
  await r.drag(const Offset(200, 300), const Offset(205, 700), ms: 380);
  await r.hold(400);
  await r.drag(const Offset(200, 160), const Offset(205, 520), ms: 420);
  await r.hold(500);
  await r.tapOn(find.text('Riverside Park').hitTestable().first);
  await r.hold(1100);
  await r.drag(const Offset(200, 480), const Offset(205, 700), ms: 420);
  await r.hold(300);
  await r.drag(const Offset(120, 360), const Offset(270, 250), ms: 500);
  await r.hold(700);
}

Future<void> _video(Recorder r) async {
  await r.open('Short video');
  await r.hold(600);
  await r.tapOn(find.byTooltip('Comments').hitTestable());
  await r.hold(700);
  await r.drag(const Offset(200, 640), const Offset(205, 420), ms: 420);
  await r.hold(600);
  await r.drag(const Offset(200, 420), const Offset(200, 720), ms: 380);
  await r.hold(300);
  // Slowly down and up again, to see the video follow.
  await r.path(
    const [
      Offset(200, 420),
      Offset(205, 640),
      Offset(200, 470),
      Offset(205, 760),
    ],
    ms: 1700,
  );
  await r.hold(700);
}

Future<void> _music(Recorder r) async {
  await r.open('Music player');
  await r.hold(500);
  await r.path(
    const [
      Offset(200, 735),
      Offset(205, 420),
      Offset(200, 560),
      Offset(205, 130),
    ],
    ms: 1700,
  );
  await r.hold(600);
  await r.drag(const Offset(200, 640), const Offset(205, 330), ms: 380);
  await r.hold(500);
  await r.drag(const Offset(200, 330), const Offset(200, 740), ms: 380);
  await r.hold(400);
  await r.tapOn(find.byTooltip('Up next').hitTestable());
  await r.hold(700);
  await r.drag(const Offset(200, 480), const Offset(205, 800), ms: 360);
  await r.hold(300);
  await r.drag(const Offset(200, 200), const Offset(205, 620), ms: 480);
  await r.hold(700);
}

Future<void> _stories(Recorder r) async {
  await r.roll();
  await r.hold(500);
  await r.tap(const Offset(58, 160));
  await r.hold(900);
  await r.tap(const Offset(330, 420));
  await r.hold(600);
  await r.path(
    const [
      Offset(340, 430),
      Offset(150, 430),
      Offset(230, 430),
      Offset(60, 430),
    ],
    ms: 1300,
  );
  await r.hold(700);
  await r.path(
    const [
      Offset(200, 330),
      Offset(190, 520),
      Offset(215, 440),
      Offset(200, 600),
    ],
    ms: 1300,
  );
  await r.hold(900);
}

Future<void> _photos(Recorder r) async {
  await r.open('Photos');
  await r.hold(400);
  await r.tap(const Offset(195, 180));
  await r.hold(600);
  await r.drag(const Offset(320, 430), const Offset(80, 430), ms: 320);
  // A PageView passes no touches on until it is completely at rest.
  await r.hold(800);
  await r.pinch(const Offset(195, 400), from: 60, to: 260, ms: 700);
  await r.hold(250);
  await r.drag(const Offset(260, 460), const Offset(150, 380), ms: 380);
  await r.hold(250);
  await r.pinch(const Offset(195, 420), from: 300, to: 60, ms: 600);
  await r.hold(400);
  await r.path(
    const [
      Offset(200, 380),
      Offset(150, 560),
      Offset(250, 500),
      Offset(230, 620),
    ],
    ms: 1300,
  );
  await r.hold(800);
}

Future<void> _today(Recorder r) async {
  await r.open('Today');
  await r.hold(400);
  await r.tap(const Offset(195, 420));
  await r.hold(900);
  await r.drag(const Offset(200, 640), const Offset(205, 380), ms: 420);
  await r.hold(400);
  await r.drag(const Offset(200, 380), const Offset(200, 760), ms: 380);
  await r.hold(400);
  await r.path(
    const [
      Offset(200, 300),
      Offset(240, 440),
      Offset(170, 420),
      Offset(200, 540),
    ],
    ms: 1300,
  );
  await r.hold(900);
}

Future<void> _share(Recorder r) async {
  await r.open('Share sheet');
  await r.hold(400);
  await r.tapOn(find.byTooltip('Share').hitTestable());
  await r.hold(600);
  await r.tapOn(find.text('Messages').hitTestable());
  await r.hold(700);
  await r.drag(const Offset(200, 600), const Offset(205, 400), ms: 380);
  await r.hold(350);
  await r.drag(const Offset(200, 400), const Offset(205, 680), ms: 320);
  await r.hold(350);
  await r.path(
    const [
      Offset(200, 300),
      Offset(205, 520),
      Offset(200, 420),
      Offset(205, 760),
    ],
    ms: 1500,
  );
  await r.hold(500);
  await r.drag(const Offset(200, 560), const Offset(205, 800), ms: 360);
  await r.hold(700);
}

const _padding =
    FakeViewPadding(top: 50 * _pixelRatio, bottom: 24 * _pixelRatio);

/// Drives the demo, and writes a picture for every frame.
class Recorder {
  Recorder._(this._tester, this._name);

  final WidgetTester _tester;
  final String _name;
  final _screen = GlobalKey();
  final _fingers = ValueNotifier<List<Offset>>(const []);
  var _isRecording = false;
  var _steps = 0;
  var _frames = 0;
  late final IOSink _sink;
  late final Process _encoder;

  Future<void> _start() async {
    await _tester.runAsync(_loadPhotos);
    await _tester.pumpWidget(
      RepaintBoundary(
        key: _screen,
        child: Stack(
          textDirection: TextDirection.ltr,
          children: [
            const AppView(),
            IgnorePointer(child: _Overlay(fingers: _fingers)),
          ],
        ),
      ),
    );
  }

  /// Opens a card of the showcase, off the record.
  Future<void> open(String title) async {
    final card = find.text(title);
    await _tester.scrollUntilVisible(
      card,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await _tester.pump();
    await _tester.tap(card);
    await hold(700);
    await roll();
  }

  /// Lets everything move for [ms].
  Future<void> hold(int ms) async {
    for (var i = 0; i < _count(ms); i++) {
      await _pump();
    }
  }

  Future<void> tapOn(Finder finder) => tap(_tester.getCenter(finder));

  Future<void> tap(Offset position) async {
    final finger = await _tester.startGesture(position);
    _fingers.value = [position];
    await hold(90);
    await finger.up();
    _fingers.value = const [];
    await _pump();
  }

  Future<void> drag(Offset from, Offset to, {required int ms}) =>
      path([from, to], ms: ms, curve: Curves.easeInOutSine);

  /// Moves a finger through [points], and slows down at each of them.
  Future<void> path(
    List<Offset> points, {
    required int ms,
    Curve curve = Curves.easeInOutSine,
  }) async {
    final finger = await _tester.startGesture(points.first);
    final count = _count(ms) ~/ (points.length - 1);
    for (var leg = 1; leg < points.length; leg++) {
      final isLast = leg == points.length - 1;
      for (var i = 1; i <= count; i++) {
        // It lets go while it is still moving.
        final progress = isLast
            ? Curves.easeInSine.transform(i / count)
            : curve.transform(i / count);
        final position = Offset.lerp(points[leg - 1], points[leg], progress)!;
        await finger.moveTo(position, timeStamp: _step * _steps);
        _fingers.value = [position];
        await _pump();
      }
    }
    await finger.up(timeStamp: _step * _steps);
    _fingers.value = const [];
  }

  Future<void> pinch(
    Offset center, {
    required double from,
    required double to,
    required int ms,
  }) async {
    Offset arm(double distance) => Offset.fromDirection(-pi / 3, distance / 2);
    final first = await _tester.startGesture(center + arm(from), pointer: 11);
    final second = await _tester.startGesture(center - arm(from), pointer: 12);
    final count = _count(ms);
    for (var i = 1; i <= count; i++) {
      final reach = arm(
        ui.lerpDouble(from, to, Curves.easeInOut.transform(i / count))!,
      );
      await first.moveTo(center + reach, timeStamp: _step * _steps);
      await second.moveTo(center - reach, timeStamp: _step * _steps);
      _fingers.value = [center + reach, center - reach];
      await _pump();
    }
    await first.up();
    await second.up();
    _fingers.value = const [];
  }

  int _count(int ms) => (ms * 1000 / _step.inMicroseconds).round();

  Future<void> _pump() async {
    await _tester.pump(_step);
    _steps++;
    if (!_isRecording || _steps % (60 ~/ _framesPerSecond) != 0) return;
    await _tester.runAsync(() async {
      final boundary =
          _screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _pixelRatio);
      final bytes = await image.toByteData();
      image.dispose();
      _sink.add(Uint8List.sublistView(bytes!));
      await _sink.flush();
      _frames++;
    });
  }

  /// What follows is a part of the recording.
  Future<void> roll() async {
    await _startEncoder();
    _isRecording = true;
  }

  Future<void> _startEncoder() async {
    await _tester.runAsync(() async {
      final size = _size * _pixelRatio;
      _encoder = await Process.start('ffmpeg', [
        ...['-y', '-loglevel', 'error', '-f', 'rawvideo'],
        ...['-pixel_format', 'rgba'],
        ...['-video_size', '${size.width.round()}x${size.height.round()}'],
        ...['-framerate', '$_framesPerSecond', '-i', '-'],
        ...['-c:v', 'libx264rgb', '-crf', '0', '-preset', 'ultrafast'],
        '$_output/$_name.mkv',
      ]);
      _sink = _encoder.stdin;
      _encoder.stderr.listen(stderr.add);
    });
  }

  Future<void> _finish() async {
    await _tester.runAsync(() async {
      await _sink.close();
      expect(await _encoder.exitCode, 0);
    });
    // ignore: avoid_print
    print('$_name: ${(_frames / _framesPerSecond).toStringAsFixed(1)} s');
    // Stops what repeats, such as a story that goes on by itself.
    await _tester.pumpWidget(const SizedBox());
  }
}

/// The status bar and home indicator of a phone, and the fingers.
class _Overlay extends StatelessWidget {
  const _Overlay({required this.fingers});

  final ValueListenable<List<Offset>> fingers;

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
        size: _size,
        child: ValueListenableBuilder(
          valueListenable: fingers,
          builder: (context, fingers, _) =>
              CustomPaint(painter: _FingerPainter(fingers)),
        ),
      );
}

class _FingerPainter extends CustomPainter {
  _FingerPainter(this.fingers);

  final List<Offset> fingers;

  @override
  void paint(Canvas canvas, Size size) {
    for (final finger in fingers) {
      canvas
        ..drawCircle(finger, 23, Paint()..color = const Color(0x59000000))
        ..drawCircle(finger, 20, Paint()..color = const Color(0xb3ffffff));
    }
  }

  @override
  bool shouldRepaint(_FingerPainter oldDelegate) =>
      fingers != oldDelegate.fingers;
}

/// Before the demo asks for them, since nothing loads while the test clock runs.
Future<void> _loadPhotos() async {
  PaintingBinding.instance.imageCache.maximumSizeBytes = 400 << 20;
  await Future.wait([
    for (final asset in {
      for (final photo in [...demoPhotos, ...galleryPhotos]) photo.asset,
    })
      _loadPhoto(asset),
  ]).timeout(const Duration(seconds: 40));
}

Future<void> _loadPhoto(String asset) {
  final loaded = Completer<void>();
  AssetImage(asset).resolve(ImageConfiguration.empty).addListener(
        ImageStreamListener(
          (image, _) {
            image.dispose();
            if (!loaded.isCompleted) loaded.complete();
          },
          onError: loaded.completeError,
        ),
      );
  return loaded.future;
}

/// Tests only have a font of boxes.
Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  final material = '$root/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      final bytes = File(path).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await load('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
  await load('Roboto', [
    '$material/Roboto-Regular.ttf',
    '$material/Roboto-Medium.ttf',
    '$material/Roboto-Bold.ttf',
  ]);
  await load('Poppins', [
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
      'assets/fonts/Poppins-$weight.ttf',
  ]);
}
