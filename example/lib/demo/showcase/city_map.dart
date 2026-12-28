import 'dart:math';

import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

/// A drawn city, so that the map demo needs no map package and no key.
class CityMap extends StatelessWidget {
  const CityMap({super.key});

  static const size = Size(1400, 1500);
  static const userPosition = Offset(690, 640);

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: size,
        painter: _CityPainter(),
        isComplex: true,
      );
}

/// A small, still part of the map around [center].
class CityMapView extends StatelessWidget {
  const CityMapView({required this.center, required this.scale, super.key});

  final Offset center;
  final double scale;

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
        size: CityMap.size,
        child: Transform(
          origin: center,
          transform: Matrix4.identity()
            ..translateByDouble(
              CityMap.size.width / 2 - center.dx,
              CityMap.size.height / 2 - center.dy,
              0,
              1,
            )
            ..scaleByDouble(scale, scale, 1, 1),
          child: const RepaintBoundary(child: CityMap()),
        ),
      );
}

class _CityPainter extends CustomPainter {
  const _CityPainter();

  static const _land = Color(0xfff3f1ec);
  static const _block = Color(0xffe8e5de);
  static const _park = Color(0xffcbe6c3);
  static const _water = Color(0xffa5d3ee);
  static const _road = Color(0xffffffff);
  static const _avenue = Color(0xffffe7a6);

  static const _columns = 14;
  static const _rows = 16;

  double _x(int column) => column * 100 + 4.0 * (column % 3);
  double _y(int row) => row * 94 + 5.0 * (row % 2);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(_land, BlendMode.src);

    final random = Random(7);
    final block = Paint()..color = _block;
    for (var column = 0; column < _columns; column++) {
      for (var row = 0; row < _rows; row++) {
        final area = Rect.fromLTRB(
          _x(column) + 12,
          _y(row) + 12,
          _x(column + 1) - 12,
          _y(row + 1) - 12,
        );
        final split = area.left + area.width * (0.35 + random.nextDouble() / 3);
        for (final house in [
          Rect.fromLTRB(area.left, area.top, split - 3, area.bottom),
          Rect.fromLTRB(
            split + 3,
            area.top,
            area.right,
            area.top + area.height * (0.4 + random.nextDouble() * 0.6),
          ),
        ]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(house, const Radius.circular(4)),
            block,
          );
        }
      }
    }

    _drawParks(canvas);
    _drawRoads(canvas, size);
    _drawRiver(canvas, size);
    _drawLabels(canvas);
    _drawUser(canvas);
  }

  void _drawParks(Canvas canvas) {
    final park = Paint()..color = _park;
    final tree = Paint()..color = const Color(0xffb3d9a9);
    final random = Random(3);
    for (final area in [
      Rect.fromLTRB(_x(8) + 8, _y(7) + 8, _x(10) - 8, _y(9) - 8),
      Rect.fromLTRB(_x(2) + 8, _y(2) + 8, _x(4) - 8, _y(4) - 8),
      Rect.fromLTRB(_x(3) + 8, _y(10) + 8, _x(5) - 8, _y(12) - 8),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(area, const Radius.circular(14)),
        park,
      );
      for (var i = 0; i < 16; i++) {
        canvas.drawCircle(
          Offset(
            area.left + 12 + random.nextDouble() * (area.width - 24),
            area.top + 12 + random.nextDouble() * (area.height - 24),
          ),
          4 + random.nextDouble() * 5,
          tree,
        );
      }
    }
  }

  void _drawRoads(Canvas canvas, Size size) {
    final street = Paint()
      ..color = _road
      ..strokeWidth = 11;
    final avenueEdge = Paint()
      ..color = const Color(0xfff2cf74)
      ..strokeWidth = 21;
    final avenue = Paint()
      ..color = _avenue
      ..strokeWidth = 18;

    // The big park has no streets through it.
    for (var column = 0; column <= _columns; column++) {
      final x = _x(column);
      if (column == 9) {
        canvas
          ..drawLine(Offset(x, 0), Offset(x, _y(7)), street)
          ..drawLine(Offset(x, _y(9)), Offset(x, size.height), street);
      } else {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), street);
      }
    }
    for (var row = 0; row <= _rows; row++) {
      final y = _y(row);
      if (row == 8) {
        canvas
          ..drawLine(Offset(0, y), Offset(_x(8), y), street)
          ..drawLine(Offset(_x(10), y), Offset(size.width, y), street);
      } else {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), street);
      }
    }
    final avenues = [
      (Offset(0, _y(5)), Offset(size.width, _y(5))),
      (Offset(_x(6), 0), Offset(_x(6), size.height)),
      (const Offset(0, 1180), const Offset(1400, 260)),
    ];
    for (final (from, to) in avenues) {
      canvas.drawLine(from, to, avenueEdge);
    }
    for (final (from, to) in avenues) {
      canvas.drawLine(from, to, avenue);
    }
  }

  void _drawRiver(Canvas canvas, Size size) {
    final river = Path()
      ..moveTo(1130, -20)
      ..cubicTo(1000, 260, 1240, 420, 1090, 700)
      ..cubicTo(980, 900, 860, 980, 900, 1200)
      ..cubicTo(920, 1320, 760, 1400, 780, 1540);
    canvas
      ..drawPath(
        river,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 92
          ..color = const Color(0xffe3ecd9),
      )
      ..drawPath(
        river,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 74
          ..color = _water,
      );
    // Bridges.
    final edge = Paint()
      ..color = const Color(0xffd9d4c8)
      ..strokeWidth = 17;
    final bridge = Paint()
      ..color = _road
      ..strokeWidth = 12;
    for (final (from, to) in [
      (Offset(1060, _y(5)), Offset(1200, _y(5))),
      (Offset(870, _y(10)), Offset(1010, _y(10))),
    ]) {
      canvas
        ..drawLine(from, to, edge)
        ..drawLine(from, to, bridge);
    }
  }

  void _drawLabels(Canvas canvas) {
    void label(
      String text,
      Offset center, {
      double angle = 0,
      Color color = const Color(0xff8b867a),
      double size = 11,
    }) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: DemoText.family,
            fontWeight: FontWeight.w600,
            fontSize: size,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(angle);
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
      canvas.restore();
      painter.dispose();
    }

    const green = Color(0xff4c8a43);
    const blue = Color(0xff4387ab);
    const gold = Color(0xff9a7a24);
    label('Riverside Park', Offset(_x(9), _y(8) + 34), color: green, size: 13);
    label('Botanic Garden', Offset(_x(3), _y(3)), color: green, size: 13);
    label('Mill Green', Offset(_x(4), _y(11)), color: green, size: 13);
    label('North River', const Offset(1098, 660), angle: -1.2, color: blue);
    label('Harbor Avenue', Offset(_x(4), _y(5)), color: gold);
    label('Grand Avenue', Offset(_x(6), _y(9)), angle: -pi / 2, color: gold);
    label('Mill Street', Offset(_x(5) + 40, _y(6)));
    label('Oak Street', Offset(_x(7) + 20, _y(4)));
    label('Canal Street', Offset(_x(7), _y(7) + 45), angle: -pi / 2);
    label('Lantern Row', Offset(_x(5), _y(8) + 45), angle: -pi / 2);
  }

  void _drawUser(Canvas canvas) {
    const position = CityMap.userPosition;
    const blue = Color(0xff0a7aff);
    canvas
      ..drawCircle(position, 34, Paint()..color = blue.withValues(alpha: 0.14))
      ..drawCircle(position, 11, Paint()..color = Colors.white)
      ..drawCircle(position, 8, Paint()..color = blue);
  }

  @override
  bool shouldRepaint(_CityPainter oldDelegate) => false;
}
