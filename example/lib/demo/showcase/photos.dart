import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/widgets/dismissible_demo.dart';
import 'package:dismissible_page_example/demo/scenarios/demo_data.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:dismissible_page_example/demo/widgets/demo_image.dart';
import 'package:dismissible_page_example/demo/widgets/dismissible_screen.dart';
import 'package:dismissible_page_example/demo/widgets/expanding_hero.dart';
import 'package:flutter/gestures.dart' show DeviceGestureSettings;
import 'package:material_ui/material_ui.dart';

/// A camera roll. A photo opens full screen, and flies back into its place in
/// the grid when it is dragged away, also after swiping to another one.
class PhotoGalleryPage extends StatefulWidget {
  const PhotoGalleryPage({super.key});

  @override
  State<PhotoGalleryPage> createState() => _PhotoGalleryPageState();
}

class _PhotoGalleryPageState extends State<PhotoGalleryPage> {
  static const _wayBack = Duration(milliseconds: 280);

  // The photo that is open. Its place in the grid is empty meanwhile.
  final _open = ValueNotifier<int?>(null);
  int _views = 0;

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  Future<void> _view(int index) async {
    final view = ++_views;
    _open.value = index;
    await context.pushTransparentRoute<void>(
      PhotoViewerPage(
        initialIndex: index,
        onChanged: (index) => _open.value = index,
      ),
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: _wayBack,
    );
    // Empty until the photo has landed in it, unless another one is open by then.
    await Future<void>.delayed(_wayBack);
    if (mounted && view == _views) _open.value = null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          leading: const DismissibleBackButton(),
          title: const Text('Photos', style: DemoText.title),
        ),
        body: GridView.builder(
          padding: EdgeInsets.fromLTRB(
            2,
            4,
            2,
            MediaQuery.paddingOf(context).bottom + 12,
          ),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 160,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
          ),
          itemCount: galleryPhotos.length * 2,
          itemBuilder: (context, index) {
            // Longer than the screen, and only the first half has heroes.
            final photo = galleryPhotos[index % galleryPhotos.length];
            final image = DemoImage(photo.asset);
            return GestureDetector(
              onTap: () => _view(index % galleryPhotos.length),
              child: index >= galleryPhotos.length
                  ? image
                  : ValueListenableBuilder(
                      valueListenable: _open,
                      builder: (context, open, child) => Opacity(
                        opacity: open == index ? 0 : 1,
                        child: child,
                      ),
                      child: ExpandingHero(
                        tag: photo.asset,
                        staysInPlace: true,
                        child: image,
                      ),
                    ),
            );
          },
        ),
      );
}

/// Swipe sideways for the next photo, pinch or double tap to zoom, and drag up
/// or down to let go of it.
class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({
    required this.initialIndex,
    this.onChanged,
    super.key,
  });

  final int initialIndex;
  final ValueChanged<int>? onChanged;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  final _liked = <int>{};

  int _fingers = 0;
  bool _isZoomed = false;
  bool _showsButtons = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onChanged?.call(_index);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _addFingers(int count) => setState(() => _fingers += count);

  void _showDetails() => context.showDismissibleSheet<void>(
        semanticLabel: 'Photo details',
        style: sheetDemoStyle,
        builder: (_, controller) => _Details(
          photo: galleryPhotos[_index],
          controller: controller,
        ),
      );

  @override
  Widget build(BuildContext context) {
    // A zoomed photo and a pinch need every drag for themselves.
    final canLeave = !_isZoomed && _fingers < 2;
    return Listener(
      onPointerDown: (_) => _addFingers(1),
      onPointerUp: (_) => _addFingers(-1),
      onPointerCancel: (_) => _addFingers(-1),
      child: DismissibleDemo(
        direction: DismissiblePageDismissDirection.vertical,
        enabled: canLeave,
        borderRadius: const DismissiblePageRadius.none(),
        minScale: 0.7,
        // The photo flies into the grid, so the page must not slide away too.
        exitsThroughHero: true,
        child: Material(
          color: Colors.transparent,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _pages,
                physics: canLeave ? null : const NeverScrollableScrollPhysics(),
                itemCount: galleryPhotos.length,
                onPageChanged: (index) {
                  setState(() => _index = index);
                  widget.onChanged?.call(index);
                },
                itemBuilder: (context, index) => HeroMode(
                  enabled: index == _index,
                  child: _ZoomablePhoto(
                    photo: galleryPhotos[index],
                    onTap: () => setState(() => _showsButtons = !_showsButtons),
                    onZoomed: (isZoomed) =>
                        setState(() => _isZoomed = isZoomed),
                  ),
                ),
              ),
              _FadesWithDrag(
                child: AnimatedOpacity(
                  opacity: _showsButtons && !_isZoomed ? 1 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: IgnorePointer(
                    ignoring: !_showsButtons || _isZoomed,
                    child: _buildButtons(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildButtons(BuildContext context) {
    final photo = galleryPhotos[_index];
    final isLiked = _liked.contains(_index);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Close photo',
                  onPressed: () => Navigator.of(context).pop(),
                  color: Colors.white,
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        photo.title,
                        style: DemoText.bodyStrong.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        photo.place,
                        style: DemoText.label.copyWith(color: Colors.white60),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                const Icon(Icons.ios_share_rounded, color: Colors.white),
                IconButton(
                  tooltip: 'Like',
                  onPressed: () => setState(
                    () => isLiked ? _liked.remove(_index) : _liked.add(_index),
                  ),
                  color: isLiked ? const Color(0xffff5c8a) : Colors.white,
                  icon: Icon(
                    isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                  ),
                ),
                IconButton(
                  tooltip: 'Details',
                  onPressed: _showDetails,
                  color: Colors.white,
                  icon: const Icon(Icons.info_outline_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Fades out as the page around it is dragged away.
class _FadesWithDrag extends StatelessWidget {
  const _FadesWithDrag({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final page = DismissiblePage.of(context);
    return ListenableBuilder(
      listenable: page,
      builder: (context, child) => Opacity(
        opacity: (1 - page.progress * 4).clamp(0.0, 1.0),
        child: child,
      ),
      child: child,
    );
  }
}

class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({
    required this.photo,
    required this.onTap,
    required this.onZoomed,
  });

  final DemoPhoto photo;
  final VoidCallback onTap;
  final ValueChanged<bool> onZoomed;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto>
    with SingleTickerProviderStateMixin {
  final _transform = TransformationController();
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..addListener(() {
      _transform.value = _tween.transform(
        Curves.easeOutCubic.transform(_zoom.value),
      );
    });
  Matrix4Tween _tween = Matrix4Tween();
  Offset _tap = Offset.zero;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_handleTransform);
  }

  @override
  void dispose() {
    _zoom.dispose();
    _transform.dispose();
    super.dispose();
  }

  void _handleTransform() {
    final isZoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (isZoomed == _isZoomed) return;
    _isZoomed = isZoomed;
    widget.onZoomed(isZoomed);
  }

  void _toggleZoom() {
    const scale = 2.6;
    _tween = Matrix4Tween(
      begin: _transform.value.clone(),
      end: _isZoomed
          ? Matrix4.identity()
          : (Matrix4.diagonal3Values(scale, scale, 1)
            ..setTranslationRaw(
              -_tap.dx * (scale - 1),
              -_tap.dy * (scale - 1),
              0,
            )),
    );
    _zoom.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: widget.onTap,
        onDoubleTapDown: (details) => _tap = details.localPosition,
        onDoubleTap: _toggleZoom,
        child: MediaQuery(
          // An InteractiveViewer takes every drag. Until the photo is zoomed it
          // lets the page have those of one finger, by being slower to react.
          data: MediaQuery.of(context).copyWith(
            gestureSettings:
                _isZoomed ? null : const DeviceGestureSettings(touchSlop: 200),
          ),
          child: InteractiveViewer(
            transformationController: _transform,
            maxScale: 5,
            child: Center(
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: ExpandingHero(
                  tag: widget.photo.asset,
                  child: DemoImage(widget.photo.asset),
                ),
              ),
            ),
          ),
        ),
      );
}

class _Details extends StatelessWidget {
  const _Details({required this.photo, required this.controller});

  final DemoPhoto photo;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: photo.title,
        child: ListView(
          controller: controller,
          shrinkWrap: true,
          children: [
            for (final (icon, title, value) in [
              (Icons.place_outlined, 'Place', photo.place),
              (Icons.camera_outlined, 'Camera', '24 mm · f/1.8 · ISO 80'),
              (Icons.photo_size_select_actual_outlined, 'Size', '12 MP'),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(title, style: DemoText.bodySmallStrong),
                trailing: Text(value, style: DemoText.bodySmall),
              ),
          ],
        ),
      );
}
