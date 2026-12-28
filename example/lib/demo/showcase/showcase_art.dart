import 'package:dismissible_page_example/demo/scenarios/demo_data.dart';
import 'package:dismissible_page_example/demo/showcase/city_map.dart';
import 'package:dismissible_page_example/demo/showcase/showcase_home.dart';
import 'package:dismissible_page_example/demo/widgets/demo_image.dart';
import 'package:material_ui/material_ui.dart';

/// A small drawing of the screen that a card of the showcase opens.
class ShowcaseArt extends StatelessWidget {
  const ShowcaseArt({required this.showcase, super.key});

  final Showcase showcase;

  @override
  Widget build(BuildContext context) {
    final (background, child) = switch (showcase) {
      Showcase.maps => (const Color(0xffd6ecd2), _maps()),
      Showcase.video => (const Color(0xffe3e0fa), _video()),
      Showcase.music => (const Color(0xfffde0e8), _music()),
      Showcase.today => (const Color(0xffffe9d2), _today()),
      Showcase.photos => (const Color(0xffd9ecfa), _photos()),
      Showcase.share => (const Color(0xffe6e9ee), _share()),
    };
    return ColoredBox(
      color: background,
      child: Center(
        child: ClipRect(
          child: OverflowBox(
            maxHeight: double.infinity,
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 18),
              child: _Phone(child: child),
            ),
          ),
        ),
      ),
    );
  }

  Widget _maps() => Stack(
        fit: StackFit.expand,
        children: [
          const ClipRect(
            child: OverflowBox(
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: CityMapView(center: Offset(640, 560), scale: 0.36),
            ),
          ),
          for (final (x, y, color) in const [
            (0.3, 0.22, Color(0xffe8833a)),
            (0.62, 0.34, Color(0xff34a853)),
            (0.45, 0.12, Color(0xff4a6cf7)),
          ])
            Align(
              alignment: FractionalOffset(x, y),
              child: _Dot(color: color, size: 12, hasBorder: true),
            ),
          const _Sheet(top: 74, child: _Lines(dots: 3)),
        ],
      );

  Widget _video() => ColoredBox(
        color: Colors.black,
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _photo(4, width: 44, height: 62),
              ),
            ),
            const _Sheet(top: 76, child: _Lines(dots: 3)),
          ],
        ),
      );

  Widget _music() => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff7b5cff), Color(0xff1b1245)],
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 16),
            _photo(5, width: 70, height: 70, radius: 8),
            const SizedBox(height: 10),
            const _Line(width: 70, color: Colors.white),
            const SizedBox(height: 6),
            const _Line(width: 44, color: Colors.white54),
            const SizedBox(height: 12),
            const _Dot(color: Colors.white, size: 20),
          ],
        ),
      );

  Widget _today() => ColoredBox(
        color: const Color(0xfff2f2f7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(10, 14, 0, 8),
              child: _Line(width: 40, color: Colors.black87),
            ),
            Center(child: _photo(12, width: 86, height: 100, radius: 10)),
          ],
        ),
      );

  Widget _photos() => Stack(
        children: [
          GridView.count(
            crossAxisCount: 3,
            primary: false,
            mainAxisSpacing: 1,
            crossAxisSpacing: 1,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final photo in galleryPhotos.take(15))
                DemoImage(photo.asset),
            ],
          ),
          const Positioned.fill(child: ColoredBox(color: Color(0x80000000))),
          Positioned(
            left: 20,
            top: 34,
            child: Transform.rotate(
              angle: 0.08,
              child: _photo(0, width: 72, height: 90, radius: 6),
            ),
          ),
        ],
      );

  Widget _share() => ColoredBox(
        color: Colors.black,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xffc3c8d0),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const _Sheet(top: 40, inset: 5, color: Color(0xffe2e5ea)),
            const _Sheet(top: 54, child: _Lines(dots: 4)),
          ],
        ),
      );

  static Widget _photo(
    int index, {
    required double width,
    required double height,
    double radius = 6,
  }) =>
      ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: width,
          height: height,
          child: DemoImage(galleryPhotos[index].asset),
        ),
      );
}

class _Phone extends StatelessWidget {
  const _Phone({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: 118,
        height: 240,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: const Color(0xff15171c),
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: ColoredBox(color: Colors.white, child: child),
        ),
      );
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.top,
    this.inset = 0,
    this.color = Colors.white,
    this.child,
  });

  final double top;
  final double inset;
  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Positioned(
        left: inset,
        right: inset,
        top: top,
        bottom: 0,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
          ),
          child: child,
        ),
      );
}

class _Lines extends StatelessWidget {
  const _Lines({required this.dots});

  final int dots;

  static const _colors = [
    Color(0xffe8833a),
    Color(0xff34a853),
    Color(0xffb0568f),
    Color(0xff0a84ff),
  ];

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const SizedBox(height: 5),
          const _Line(width: 18, color: Colors.black12, height: 3),
          for (var i = 0; i < dots; i++)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 7, 10, 0),
              child: Row(
                children: [
                  _Dot(color: _colors[i % _colors.length], size: 12),
                  const SizedBox(width: 7),
                  _Line(width: 48.0 - i * 6, color: Colors.black26),
                ],
              ),
            ),
        ],
      );
}

class _Line extends StatelessWidget {
  const _Line({required this.width, required this.color, this.height = 5});

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(height / 2),
        ),
      );
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.color,
    required this.size,
    this.hasBorder = false,
  });

  final Color color;
  final double size;
  final bool hasBorder;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border:
              hasBorder ? Border.all(color: Colors.white, width: 1.5) : null,
        ),
      );
}
