import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/scenarios/demo_data.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/showcase/city_map.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:dismissible_page_example/demo/widgets/demo_image.dart';
import 'package:material_ui/material_ui.dart';

const _blue = Color(0xff0a7aff);

class MapPlace {
  const MapPlace(
    this.name,
    this.kind,
    this.walk,
    this.icon,
    this.color,
    this.position,
    this.photos,
  );

  final String name;
  final String kind;
  final String walk;
  final IconData icon;
  final Color color;

  /// Where it is on the [CityMap].
  final Offset position;

  /// Which of the [galleryPhotos] show it.
  final List<int> photos;
}

const mapPlaces = <MapPlace>[
  MapPlace(
    'Corner Cafe',
    'Coffee',
    '4 min',
    Icons.local_cafe_rounded,
    Color(0xffe8833a),
    Offset(655, 560),
    [13, 3, 15, 11],
  ),
  MapPlace(
    'Riverside Park',
    'Park',
    '9 min',
    Icons.park_rounded,
    Color(0xff34a853),
    Offset(860, 742),
    [10, 12, 4, 1],
  ),
  MapPlace(
    'Modern Art Hall',
    'Museum',
    '12 min',
    Icons.museum_rounded,
    Color(0xffb0568f),
    Offset(505, 705),
    [5, 11, 15, 13],
  ),
  MapPlace(
    'Harbor Books',
    'Bookshop',
    '14 min',
    Icons.menu_book_rounded,
    Color(0xff8a6d3b),
    Offset(775, 425),
    [13, 3, 15, 9],
  ),
  MapPlace(
    'Napoli Pizza',
    'Restaurant',
    '16 min',
    Icons.local_pizza_rounded,
    Color(0xffe0483e),
    Offset(560, 860),
    [7, 13, 15, 11],
  ),
  MapPlace(
    'Central Station',
    'Transit',
    '18 min',
    Icons.train_rounded,
    Color(0xff4a6cf7),
    Offset(420, 480),
    [15, 5, 11, 13],
  ),
];

/// A map with a sheet that never leaves: small, half open, or the whole screen.
/// The map stays usable behind it, and its buttons ride on the sheet.
class MapsPage extends StatefulWidget {
  const MapsPage({super.key});

  @override
  State<MapsPage> createState() => _MapsPageState();
}

class _MapsPageState extends State<MapsPage>
    with SingleTickerProviderStateMixin {
  static const _half = DismissibleSheetDetent.fraction(0.46);
  static const _full = DismissibleSheetDetent.fullPage();

  final _sheet = DismissibleSheetController();
  final _camera = TransformationController();
  late final _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..addListener(_moveCamera);

  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  double _fromScale = 1;
  bool _hasCamera = false;
  MapPlace? _place;

  DismissibleSheetDetent get _peek => DismissibleSheetDetent.pixels(
        // The search field, or the name and the buttons of a place.
        (_place == null ? 104 : 156) + MediaQuery.paddingOf(context).bottom,
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasCamera) return;
    _hasCamera = true;
    _moveCameraTo(const Offset(655, 640), 1);
  }

  @override
  void dispose() {
    _flight.dispose();
    _camera.dispose();
    _sheet.dispose();
    super.dispose();
  }

  // The middle of the part of the map that a half open sheet leaves visible.
  Offset get _focus {
    final size = MediaQuery.sizeOf(context);
    return Offset(size.width / 2, size.height * 0.31);
  }

  void _moveCameraTo(Offset center, double scale) {
    final size = MediaQuery.sizeOf(context);
    final map = CityMap.size * scale;
    final topLeft = center * scale - _focus;
    // Kept on the map, or it would jump when it is dragged at its edge.
    final left = min(max(0.0, topLeft.dx), max(0.0, map.width - size.width));
    final top = min(max(0.0, topLeft.dy), max(0.0, map.height - size.height));
    _camera.value = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(-left, -top, 0);
  }

  void _moveCamera() {
    final progress = Curves.easeInOutCubic.transform(_flight.value);
    _moveCameraTo(
      Offset.lerp(_from, _to, progress)!,
      lerpDouble(_fromScale, 1, progress)!,
    );
  }

  void _flyTo(Offset position) {
    _from = _camera.toScene(_focus);
    _fromScale = _camera.value.getMaxScaleOnAxis();
    _to = position;
    _flight.forward(from: 0);
  }

  void _open(MapPlace place) {
    setState(() => _place = place);
    _flyTo(place.position);
    _sheet.animateTo(_half);
  }

  void _handleMapTouched() {
    _flight.stop();
    if (_sheet.detent == _half) _sheet.animateTo(_peek);
  }

  @override
  Widget build(BuildContext context) {
    final place = _place;
    return SheetDemoTheme(
      child: Material(
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                transformationController: _camera,
                constrained: false,
                minScale: 0.8,
                maxScale: 3,
                onInteractionStart: (_) => _handleMapTouched(),
                child: _Map(selected: place, onSelected: _open),
              ),
            ),
            _MapButtons(
              sheet: _sheet,
              onLocate: () => _flyTo(CityMap.userPosition),
            ),
            DismissibleSheet(
              sheetController: _sheet,
              semanticLabel: 'Places',
              detents: [_peek, _half, _full],
              initialDetent: _half,
              collapseOnBack: true,
              style: const DismissibleSheetStyle(
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              builder: (context, controller) => Material(
                color: Colors.white,
                child: SafeArea(
                  bottom: false,
                  child: place == null
                      ? _PlaceList(controller: controller, onOpen: _open)
                      : _PlaceDetails(
                          key: ValueKey(place.name),
                          place: place,
                          controller: controller,
                          onClose: () => setState(() => _place = null),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Map extends StatelessWidget {
  const _Map({required this.selected, required this.onSelected});

  final MapPlace? selected;
  final ValueChanged<MapPlace> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
        size: CityMap.size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const RepaintBoundary(child: CityMap()),
            for (final place in mapPlaces)
              Positioned(
                left: place.position.dx - 50,
                top: place.position.dy - 50,
                width: 100,
                height: 50,
                child: _Pin(
                  place: place,
                  isSelected: place == selected,
                  onTap: () => onSelected(place),
                ),
              ),
          ],
        ),
      );
}

class _Pin extends StatelessWidget {
  const _Pin({
    required this.place,
    required this.isSelected,
    required this.onTap,
  });

  final MapPlace place;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.bottomCenter,
        child: Semantics(
          button: true,
          label: place.name,
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedScale(
              scale: isSelected ? 1.5 : 1,
              alignment: Alignment.bottomCenter,
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutBack,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: place.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(place.icon, color: Colors.white, size: 16),
              ),
            ),
          ),
        ),
      );
}

/// Buttons that stay right above the sheet, and fade once it covers the map.
class _MapButtons extends StatelessWidget {
  const _MapButtons({required this.sheet, required this.onLocate});

  final DismissibleSheetController sheet;
  final VoidCallback onLocate;

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: LayoutBuilder(
          builder: (context, constraints) => ListenableBuilder(
            listenable: sheet,
            builder: (context, child) {
              final height = constraints.maxHeight;
              final covered = sheet.extent / height;
              return Stack(
                children: [
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: sheet.extent + 14,
                    child: Opacity(
                      opacity: (1 - (covered - 0.5) * 8).clamp(0.0, 1.0),
                      child: child,
                    ),
                  ),
                ],
              );
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _MapButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                ),
                _MapButton(
                  icon: Icons.near_me_rounded,
                  tooltip: 'My location',
                  onPressed: onLocate,
                ),
              ],
            ),
          ),
        ),
      );
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        elevation: 3,
        shadowColor: Colors.black45,
        borderRadius: BorderRadius.circular(14),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, color: _blue, size: 22),
        ),
      );
}

class _PlaceList extends StatelessWidget {
  const _PlaceList({required this.controller, required this.onOpen});

  final ScrollController controller;
  final ValueChanged<MapPlace> onOpen;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const SheetHandle(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 2, 16, 8),
            // It opens the sheet fully by itself, to make room for the keyboard.
            child: TextField(
              style: DemoText.body,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search the city',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              controller: controller,
              padding: EdgeInsets.only(
                top: 4,
                bottom: 20 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                const _SectionTitle('Nearby'),
                for (final place in mapPlaces)
                  _PlaceTile(place: place, onTap: () => onOpen(place)),
                const _SectionTitle('Guides'),
                SizedBox(
                  height: 190,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: 5,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, index) =>
                        _GuideCard(photo: galleryPhotos[index * 3]),
                  ),
                ),
                const _SectionTitle('Recent'),
                for (final place in mapPlaces.reversed)
                  _PlaceTile(place: place, onTap: () => onOpen(place)),
              ],
            ),
          ),
        ],
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
        child: Text(text, style: DemoText.subheading),
      );
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile({required this.place, required this.onTap});

  final MapPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: place.color,
          child: Icon(place.icon, color: Colors.white, size: 20),
        ),
        title: Text(place.name, style: DemoText.bodyStrong),
        subtitle: Text(
          '${place.kind} · ${place.walk} walk',
          style: DemoText.label.copyWith(color: Colors.black54),
        ),
      );
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({required this.photo});

  final DemoPhoto photo;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 150,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DemoImage(photo.asset),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xb3000000)],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    photo.title,
                    style: DemoText.bodyStrong.copyWith(color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _PlaceDetails extends StatelessWidget {
  const _PlaceDetails({
    required this.place,
    required this.controller,
    required this.onClose,
    super.key,
  });

  final MapPlace place;
  final ScrollController controller;
  final VoidCallback onClose;

  static const _hours = [
    ('Monday to Thursday', '8:00 – 19:00'),
    ('Friday', '8:00 – 22:00'),
    ('Saturday', '9:00 – 22:00'),
    ('Sunday', '10:00 – 17:00'),
  ];

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const SheetHandle(),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 10, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(place.name, style: DemoText.titleSemiBold),
                      Text(
                        '${place.kind} · Open now',
                        style: DemoText.caption.copyWith(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Close place',
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: controller,
              padding: EdgeInsets.only(
                bottom: 20 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      _Action(
                        icon: Icons.directions_walk_rounded,
                        label: place.walk,
                        isPrimary: true,
                      ),
                      const _Action(icon: Icons.call_rounded, label: 'Call'),
                      const _Action(icon: Icons.language, label: 'Website'),
                      const _Action(
                        icon: Icons.bookmark_rounded,
                        label: 'Save',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 170,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: place.photos.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, index) => ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: index == 0 ? 240 : 150,
                        child: DemoImage(
                          galleryPhotos[place.photos[index]].asset,
                        ),
                      ),
                    ),
                  ),
                ),
                const _SectionTitle('Hours'),
                for (final (day, time) in _hours)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
                    child: Row(
                      children: [
                        Expanded(child: Text(day, style: DemoText.bodySmall)),
                        Text(time, style: DemoText.bodySmall),
                      ],
                    ),
                  ),
                const _SectionTitle('Reviews'),
                for (final (name, text, time) in demoComments)
                  ListTile(
                    title: Text(name, style: DemoText.bodySmallStrong),
                    subtitle: Text(text, style: DemoText.caption),
                    trailing: Text(
                      time,
                      style: DemoText.label.copyWith(color: Colors.black45),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    this.isPrimary = false,
  });

  final IconData icon;
  final String label;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final color = isPrimary ? Colors.white : _blue;
    return Expanded(
      child: Container(
        height: 58,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: isPrimary ? _blue : const Color(0xfff0f2f5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 2),
            Text(label, style: DemoText.microStrong.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}
