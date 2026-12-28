import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/scenarios/demo_data.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:dismissible_page_example/demo/widgets/demo_image.dart';
import 'package:material_ui/material_ui.dart';

const _barHeight = 64.0;
const _barMargin = 8.0;
const _tabsHeight = 58.0;

/// A music library whose mini player grows into the full player under the
/// finger. It is one persistent sheet, so there is no route and no [Hero]: the
/// artwork, the corners and the tab bar all follow the position of the sheet.
class MusicPage extends StatefulWidget {
  const MusicPage({super.key});

  @override
  State<MusicPage> createState() => _MusicPageState();
}

class _MusicPageState extends State<MusicPage>
    with SingleTickerProviderStateMixin {
  static const _full = DismissibleSheetDetent.fullPage();

  final _sheet = DismissibleSheetController();
  late final _playback = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 3, seconds: 24),
    value: 0.32,
  )..forward();
  int _current = 0;

  double get _miniExtent =>
      _barHeight +
      _barMargin +
      _tabsHeight +
      MediaQuery.paddingOf(context).bottom;

  DismissibleSheetDetent get _mini =>
      DismissibleSheetDetent.pixels(_miniExtent);

  @override
  void dispose() {
    _playback.dispose();
    _sheet.dispose();
    super.dispose();
  }

  void _togglePlaying() => setState(
        () => _playback.isAnimating ? _playback.stop() : _playback.forward(),
      );

  void _play(int index) => setState(() {
        _current = index % demoTracks.length;
        _playback.forward(from: 0);
      });

  Future<void> _showQueue() => context.showDismissibleSheet<void>(
        semanticLabel: 'Up next',
        detents: const [
          DismissibleSheetDetent.fraction(0.5),
          DismissibleSheetDetent.fraction(0.9),
        ],
        style: sheetDemoStyle,
        builder: (context, controller) => SheetScaffold(
          title: 'Up next',
          child: ListView(
            controller: controller,
            children: [
              for (var i = 1; i <= 15; i++)
                _TrackTile(
                  track: demoTracks[(_current + i) % demoTracks.length],
                  onTap: () {
                    _play(_current + i);
                    Navigator.of(context).pop();
                  },
                ),
            ],
          ),
        ),
      );

  /// From 0.0 as a mini player to 1.0 as a full page.
  double _opennessIn(double height) {
    if (!_sheet.isAttached || height <= _miniExtent) return 0;
    return ((_sheet.extent - _miniExtent) / (height - _miniExtent))
        .clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final track = demoTracks[_current];
    return SheetDemoTheme(
      child: Material(
        color: Colors.white,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxHeight;
            return Stack(
              children: [
                _Library(
                  current: track,
                  bottomPadding: _miniExtent + 12,
                  onPlay: _play,
                ),
                DismissibleSheet(
                  sheetController: _sheet,
                  collapseOnBack: true,
                  semanticLabel: 'Player',
                  detents: [_mini, _full],
                  // The player draws its own corners, which change on the way.
                  style: const DismissibleSheetStyle(
                    borderRadius: BorderRadius.zero,
                  ),
                  builder: (context, controller) => _Player(
                    track: track,
                    sheet: _sheet,
                    controller: controller,
                    playback: _playback,
                    openness: () => _opennessIn(height),
                    onOpen: () => _sheet.animateTo(_full),
                    onClose: () => _sheet.animateTo(_mini),
                    onToggle: _togglePlaying,
                    onSkip: (by) => _play(_current + by),
                    onQueue: _showQueue,
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: ListenableBuilder(
                    listenable: _sheet,
                    builder: (context, child) => FractionalTranslation(
                      translation: Offset(0, _opennessIn(height) * 1.6),
                      child: child,
                    ),
                    child: const _Tabs(),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs();

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: _tabsHeight,
            child: Row(
              children: [
                for (final (icon, label) in const [
                  (Icons.home_rounded, 'Home'),
                  (Icons.search_rounded, 'Search'),
                  (Icons.library_music_rounded, 'Library'),
                ])
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icon,
                          color: label == 'Library'
                              ? Colors.black
                              : Colors.black38,
                        ),
                        Text(
                          label,
                          style: DemoText.micro.copyWith(
                            color: label == 'Library'
                                ? Colors.black
                                : Colors.black45,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}

class _Library extends StatelessWidget {
  const _Library({
    required this.current,
    required this.bottomPadding,
    required this.onPlay,
  });

  final DemoTrack current;
  final double bottomPadding;
  final ValueChanged<int> onPlay;

  @override
  Widget build(BuildContext context) => ListView(
        // The player's list is the one that moves the sheet.
        primary: false,
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + 4,
          bottom: bottomPadding,
        ),
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, end: 20),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                ),
                const Text('Your library', style: DemoText.titleLarge),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 176,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: demoTracks.length,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (context, index) => GestureDetector(
                onTap: () => onPlay(index),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox.square(
                      dimension: 140,
                      child: _Artwork(track: demoTracks[index], radius: 14),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      demoTracks[index].title,
                      style: DemoText.captionStrong,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text('Recently played', style: DemoText.subheading),
          ),
          for (var i = 0; i < 15; i++)
            _TrackTile(
              track: demoTracks[i % demoTracks.length],
              isPlaying: i < demoTracks.length && demoTracks[i] == current,
              onTap: () => onPlay(i),
            ),
        ],
      );
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    required this.track,
    required this.onTap,
    this.isPlaying = false,
  });

  final DemoTrack track;
  final VoidCallback onTap;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        leading: SizedBox.square(
          dimension: 48,
          child: _Artwork(track: track, radius: 10),
        ),
        title: Text(
          track.title,
          style: DemoText.bodySmallStrong,
        ),
        subtitle: Text(
          track.artist,
          style: DemoText.label.copyWith(color: Colors.black54),
        ),
        trailing:
            isPlaying ? Icon(Icons.graphic_eq_rounded, color: track.top) : null,
      );
}

/// Both players in one: [openness] fades between them, and moves the artwork.
class _Player extends StatelessWidget {
  const _Player({
    required this.track,
    required this.sheet,
    required this.controller,
    required this.playback,
    required this.openness,
    required this.onOpen,
    required this.onClose,
    required this.onToggle,
    required this.onSkip,
    required this.onQueue,
  });

  final DemoTrack track;
  final DismissibleSheetController sheet;
  final ScrollController controller;
  final AnimationController playback;
  final ValueGetter<double> openness;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final VoidCallback onToggle;
  final ValueChanged<int> onSkip;
  final VoidCallback onQueue;

  static const _artworkInBar = Rect.fromLTWH(9, 9, 46, 46);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          // The status bar is only added to the padding of the sheet once it is
          // almost there, so this takes the height that never changes.
          final top = MediaQuery.viewPaddingOf(context).top;
          final side = min(size.width - 56, size.height * 0.4);
          final artworkInPage = Rect.fromLTWH(
            (size.width - side) / 2,
            top + 64,
            side,
            side,
          );
          // Built once: only their opacity and place change with the sheet.
          final page = _FullPlayer(
            track: track,
            controller: controller,
            playback: playback,
            artwork: artworkInPage,
            onClose: onClose,
            onToggle: onToggle,
            onSkip: onSkip,
            onQueue: onQueue,
          );
          final bar = _MiniPlayer(
            track: track,
            isPlaying: playback.isAnimating,
            onOpen: onOpen,
            onToggle: onToggle,
          );
          final artwork = _Artwork(track: track, radius: 0);

          return DismissibleSheetVisibleArea(
            child: ListenableBuilder(
              listenable: Listenable.merge([sheet, controller]),
              builder: (context, _) {
                final open = openness();
                final scrolled =
                    controller.hasClients ? controller.offset : 0.0;
                final place = Rect.lerp(
                  _artworkInBar,
                  artworkInPage.translate(0, -scrolled),
                  open,
                )!;
                final shrunk = 1 - open;
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    _barMargin * shrunk,
                    0,
                    _barMargin * shrunk,
                    (_tabsHeight +
                            _barMargin +
                            MediaQuery.viewPaddingOf(context).bottom) *
                        shrunk,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      // Round on the way, and square as a page.
                      open < 0.9 ? 16 + 20 * open : 340 * shrunk,
                    ),
                    child: _Backdrop(
                      track: track,
                      open: open,
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minWidth: size.width,
                        maxWidth: size.width,
                        minHeight: size.height,
                        maxHeight: size.height,
                        child: Stack(
                          children: [
                            _Layer(
                              opacity: (open - 0.1) * 4,
                              // Its text stays right below the artwork.
                              child: Transform.translate(
                                offset: Offset(
                                  0,
                                  place.bottom -
                                      artworkInPage.bottom +
                                      scrolled,
                                ),
                                child: page,
                              ),
                            ),
                            if (open < 1)
                              _Layer(
                                opacity: 1 - open * 5,
                                child: Align(
                                  alignment: Alignment.topCenter,
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: _barMargin * shrunk,
                                    ),
                                    child: bar,
                                  ),
                                ),
                              ),
                            Positioned.fromRect(
                              rect: place.translate(_barMargin * shrunk, 0),
                              child: IgnorePointer(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    lerpDouble(10, 24, open)!,
                                  ),
                                  child: artwork,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      );
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({
    required this.track,
    required this.open,
    required this.child,
  });

  final DemoTrack track;
  final double open;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(track.bottom, track.top, open)!, track.bottom],
          ),
        ),
        child: Material(type: MaterialType.transparency, child: child),
      );
}

/// Can only be used while it is the more visible one.
class _Layer extends StatelessWidget {
  const _Layer({required this.opacity, required this.child});

  final double opacity;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: IgnorePointer(
          ignoring: opacity < 0.5,
          child: ExcludeSemantics(
            excluding: opacity < 0.5,
            child: Opacity(opacity: opacity.clamp(0.0, 1.0), child: child),
          ),
        ),
      );
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({
    required this.track,
    required this.isPlaying,
    required this.onOpen,
    required this.onToggle,
  });

  final DemoTrack track;
  final bool isPlaying;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onOpen,
        child: SizedBox(
          height: _barHeight,
          child: Row(
            children: [
              const SizedBox(width: 67),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      style: DemoText.bodySmallStrong
                          .copyWith(color: Colors.white),
                    ),
                    Text(
                      track.artist,
                      style: DemoText.label.copyWith(color: Colors.white60),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isPlaying ? 'Pause' : 'Play',
                onPressed: onToggle,
                color: Colors.white,
                icon: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 30,
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      );
}

class _FullPlayer extends StatelessWidget {
  const _FullPlayer({
    required this.track,
    required this.controller,
    required this.playback,
    required this.artwork,
    required this.onClose,
    required this.onToggle,
    required this.onSkip,
    required this.onQueue,
  });

  final DemoTrack track;
  final ScrollController controller;
  final AnimationController playback;

  /// Where the artwork is, which is drawn on top of this.
  final Rect artwork;
  final VoidCallback onClose;
  final VoidCallback onToggle;
  final ValueChanged<int> onSkip;
  final VoidCallback onQueue;

  static const _lyrics = [
    'Headlights on the water',
    'Nobody else awake',
    'We took the longer way home',
    'For the longer road’s sake',
    'Windows down in winter',
    'Radio turned low',
    'You said nothing for an hour',
    'And I said, I know',
    'Midnight, midnight driving',
    'All the signals green',
    'Every town a rumor',
    'Every light a scene',
  ];

  @override
  Widget build(BuildContext context) => ListView(
        controller: controller,
        padding: EdgeInsets.only(
          top: artwork.top - 56,
          bottom: 28 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        children: [
          SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Close player',
                    onPressed: onClose,
                    color: Colors.white,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  ),
                  Expanded(
                    child: Text(
                      'PLAYING FROM YOUR LIBRARY',
                      textAlign: TextAlign.center,
                      style: DemoText.microStrong
                          .copyWith(color: Colors.white70, letterSpacing: 1.2),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Up next',
                    onPressed: onQueue,
                    color: Colors.white,
                    icon: const Icon(Icons.queue_music_rounded),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: artwork.height + 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  track.title,
                  style: DemoText.titleLarge.copyWith(color: Colors.white),
                ),
                Text(
                  track.artist,
                  style: DemoText.body.copyWith(color: Colors.white70),
                ),
                const SizedBox(height: 14),
                _Progress(playback: playback),
                const SizedBox(height: 10),
                _buildControls(),
                const SizedBox(height: 32),
                _buildLyrics(),
              ],
            ),
          ),
        ],
      );

  Widget _buildControls() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Icon(Icons.shuffle_rounded, color: Colors.white60),
          IconButton(
            tooltip: 'Previous',
            onPressed: () => onSkip(demoTracks.length - 1),
            color: Colors.white,
            icon: const Icon(Icons.skip_previous_rounded, size: 40),
          ),
          IconButton.filled(
            tooltip: playback.isAnimating ? 'Pause' : 'Play',
            onPressed: onToggle,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: track.bottom,
              fixedSize: const Size.square(68),
            ),
            icon: Icon(
              playback.isAnimating
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
              size: 38,
            ),
          ),
          IconButton(
            tooltip: 'Next',
            onPressed: () => onSkip(1),
            color: Colors.white,
            icon: const Icon(Icons.skip_next_rounded, size: 40),
          ),
          const Icon(Icons.repeat_rounded, color: Colors.white60),
        ],
      );

  Widget _buildLyrics() => DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lyrics',
                style: DemoText.bodyStrong.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 10),
              for (final (index, line) in _lyrics.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(
                    line,
                    style: DemoText.heading.copyWith(
                      color: index < 3 ? Colors.white : Colors.white38,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.playback});

  final AnimationController playback;

  String _format(double fraction) {
    final seconds = (playback.duration!.inSeconds * fraction).round();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: playback,
        builder: (context, _) => Column(
          children: [
            SliderTheme(
              data: const SliderThemeData(
                activeTrackColor: Colors.white,
                inactiveTrackColor: Colors.white24,
                thumbColor: Colors.white,
                overlayColor: Colors.white12,
                trackHeight: 4,
                padding: EdgeInsets.symmetric(vertical: 10),
                thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
              ),
              child: Slider(
                value: playback.value,
                onChanged: (value) {
                  final isPlaying = playback.isAnimating;
                  playback.value = value;
                  if (isPlaying) playback.forward();
                },
              ),
            ),
            DefaultTextStyle(
              style: DemoText.label.copyWith(color: Colors.white60),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_format(playback.value)),
                  Text('-${_format(1 - playback.value)}'),
                ],
              ),
            ),
          ],
        ),
      );
}

/// The cover of a track: a picture in the colors of the track.
class _Artwork extends StatelessWidget {
  const _Artwork({required this.track, required this.radius});

  final DemoTrack track;
  final double radius;

  static final _photos = {
    for (final (index, photo) in const [5, 6, 2, 8, 14].indexed)
      demoTracks[index]: galleryPhotos[photo],
  };

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DemoImage(_photos[track]!.asset),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    track.top.withValues(alpha: 0.55),
                    track.bottom.withValues(alpha: 0.55),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}
