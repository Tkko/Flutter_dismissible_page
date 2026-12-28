import 'dart:math';

import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/widgets/dismissible_demo.dart';
import 'package:dismissible_page_example/demo/scenarios/demo_data.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:dismissible_page_example/demo/widgets/demo_image.dart';
import 'package:dismissible_page_example/demo/widgets/expanding_hero.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:material_ui/material_ui.dart';

const _avatarSize = 66.0;

/// A row of round avatars. Each opens its stories, which shrink back into the
/// avatar when they are pulled down.
class StoriesRow extends StatefulWidget {
  const StoriesRow({super.key});

  @override
  State<StoriesRow> createState() => _StoriesRowState();
}

class _StoriesRowState extends State<StoriesRow> {
  final _seen = <DemoAuthor>{};

  Future<void> _open(int index) => context.pushTransparentRoute(
        StoriesPage(
          initialAuthor: index,
          onSeen: (author) => setState(() => _seen.add(author)),
        ),
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 300),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 104,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: demoAuthors.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (context, index) {
            final author = demoAuthors[index];
            return Semantics(
              button: true,
              label: 'Stories of ${author.name}',
              onTap: () => _open(index),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => _open(index),
                child: Column(
                  children: [
                    _Ring(
                      isSeen: _seen.contains(author),
                      child: ExpandingHero(
                        tag: author.tag,
                        radius: _avatarSize / 2,
                        staysInPlace: true,
                        child: DemoImage(author.photos.first.asset),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(author.name, style: DemoText.label),
                  ],
                ),
              ),
            );
          },
        ),
      );
}

class _Ring extends StatelessWidget {
  const _Ring({required this.isSeen, required this.child});

  final bool isSeen;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isSeen ? Colors.black12 : null,
          gradient: isSeen
              ? null
              : const LinearGradient(
                  begin: Alignment.bottomLeft,
                  end: Alignment.topRight,
                  colors: [
                    Color(0xffffb347),
                    Color(0xffff3d77),
                    Color(0xff9b4dff),
                  ],
                ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(2.5),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: Padding(
              padding: const EdgeInsets.all(2.5),
              child: SizedBox.square(dimension: _avatarSize, child: child),
            ),
          ),
        ),
      );
}

/// Stories that turn like a cube between authors, advance by themselves, pause
/// while held, and fly back into their avatar when they are pulled down.
class StoriesPage extends StatefulWidget {
  const StoriesPage({required this.initialAuthor, this.onSeen, super.key});

  final int initialAuthor;
  final ValueChanged<DemoAuthor>? onSeen;

  @override
  State<StoriesPage> createState() => _StoriesPageState();
}

class _StoriesPageState extends State<StoriesPage>
    with SingleTickerProviderStateMixin {
  late final _pages = PageController(initialPage: widget.initialAuthor);
  late final _timer = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      // It keeps running while the page leaves.
      if (ModalRoute.of(context)?.isCurrent ?? false) _go(1);
    });

  late int _author = widget.initialAuthor;

  // Which photo of each author is open.
  final _photos = List.filled(demoAuthors.length, 0);
  bool _isHeld = false;
  Duration _heldSince = Duration.zero;
  bool _wasHeldLong = false;
  bool _isReplying = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _start() {
    _timer.forward(from: 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onSeen?.call(demoAuthors[_author]);
    });
  }

  void _setHeld(bool isHeld) {
    setState(() => _isHeld = isHeld);
    _resumeOrPause();
  }

  void _resumeOrPause() {
    if (_isHeld || _isReplying) {
      _timer.stop();
    } else {
      // It is over if the turn to the next author was stopped by a finger.
      _timer.forward(from: _timer.isCompleted ? 0 : null);
    }
  }

  /// A finger that only held the story to pause it does not turn it.
  void _handleTap(int by) {
    if (!_wasHeldLong) _go(by);
  }

  /// Goes to the next photo, or the previous one if [by] is -1.
  void _go(int by) {
    final photo = _photos[_author] + by;
    if (photo >= 0 && photo < demoAuthors[_author].photos.length) {
      setState(() => _photos[_author] = photo);
      _timer.forward(from: 0);
      return;
    }
    final author = _author + by;
    if (author < 0) {
      _timer.forward(from: 0);
    } else if (author >= demoAuthors.length) {
      Navigator.of(context).pop();
    } else {
      _pages.animateToPage(
        author,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _handleAuthorChanged(int author) {
    setState(() => _author = author);
    _start();
  }

  Future<void> _reply() async {
    _isReplying = true;
    _resumeOrPause();
    final name = demoAuthors[_author].name;
    await context.showDismissibleSheet<void>(
      semanticLabel: 'Reply',
      dismissKeyboardOnDrag: true,
      style: sheetDemoStyle,
      builder: (context, _) => _ReplySheet(name: name),
    );
    if (!mounted) return;
    _isReplying = false;
    _resumeOrPause();
  }

  @override
  Widget build(BuildContext context) => DismissibleDemo(
        direction: DismissiblePageDismissDirection.down,
        // The photo flies into its avatar, so the page must not slide away too.
        exitsThroughHero: true,
        child: Listener(
          onPointerDown: (event) {
            _heldSince = event.timeStamp;
            _setHeld(true);
          },
          // Comes before the tap that it completes.
          onPointerUp: (event) {
            _wasHeldLong = event.timeStamp - _heldSince >= kLongPressTimeout;
            _setHeld(false);
          },
          onPointerCancel: (_) => _setHeld(false),
          child: Material(
            color: Colors.transparent,
            child: PageView.builder(
              controller: _pages,
              itemCount: demoAuthors.length,
              onPageChanged: _handleAuthorChanged,
              itemBuilder: (context, index) => _CubeFace(
                controller: _pages,
                index: index,
                fallbackPage: widget.initialAuthor,
                child: HeroMode(
                  enabled: index == _author,
                  child: _Story(
                    author: demoAuthors[index],
                    photo: _photos[index],
                    timer: index == _author ? _timer : null,
                    onStep: _handleTap,
                    onReply: _reply,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Turns a page of a [PageView] like the side of a cube.
class _CubeFace extends StatelessWidget {
  const _CubeFace({
    required this.controller,
    required this.index,
    required this.fallbackPage,
    required this.child,
  });

  final PageController controller;
  final int index;
  final int fallbackPage;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        child: child,
        builder: (context, child) {
          final position = controller.position;
          final page = position.hasContentDimensions
              ? controller.page!
              : fallbackPage.toDouble();
          final turn = (index - page).clamp(-1.0, 1.0);
          if (turn == 0) return child!;
          return Transform(
            alignment: turn > 0 ? Alignment.centerLeft : Alignment.centerRight,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(-turn * pi / 2),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              // The side that turns away gets darker.
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.5 * turn.abs()),
              ),
              child: child,
            ),
          );
        },
      );
}

class _Story extends StatelessWidget {
  const _Story({
    required this.author,
    required this.photo,
    required this.timer,
    required this.onStep,
    required this.onReply,
  });

  final DemoAuthor author;
  final int photo;

  /// Null while another author is open.
  final Animation<double>? timer;
  final ValueChanged<int> onStep;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    // What is on top of the photo is gone before the photo lands.
    final page = DismissiblePage.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        ExpandingHero(
          tag: author.tag,
          child: DemoImage(author.photos[photo].asset),
        ),
        ListenableBuilder(
          listenable: page,
          builder: (context, child) => Opacity(
            opacity: (1 - page.progress * 4).clamp(0.0, 1.0),
            child: child,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, 0.2, 0.8, 1],
                    colors: [
                      Color(0x80000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0x80000000),
                    ],
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final width = MediaQuery.sizeOf(context).width;
                  onStep(details.localPosition.dx < width / 3 ? -1 : 1);
                },
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Column(
                    children: [
                      _buildProgress(),
                      const SizedBox(height: 10),
                      _buildHeader(context),
                      const Spacer(),
                      _buildReplyField(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProgress() => Row(
        children: [
          for (var i = 0; i < author.photos.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: ListenableBuilder(
                    listenable: timer ?? kAlwaysDismissedAnimation,
                    builder: (context, _) => LinearProgressIndicator(
                      minHeight: 3,
                      color: Colors.white,
                      backgroundColor: Colors.white38,
                      value: i < photo
                          ? 1
                          : i > photo
                              ? 0
                              : timer?.value ?? 0,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );

  Widget _buildHeader(BuildContext context) => Row(
        children: [
          const SizedBox(width: 4),
          ClipOval(
            child: SizedBox.square(
              dimension: 34,
              child: DemoImage(author.photos.first.asset),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${author.name}  ·  ${author.photos[photo].place}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DemoText.bodySmallStrong.copyWith(color: Colors.white),
            ),
          ),
          IconButton(
            tooltip: 'Close stories',
            onPressed: () => Navigator.of(context).pop(),
            color: Colors.white,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      );

  Widget _buildReplyField() => Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: onReply,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white70),
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(46),
                alignment: AlignmentDirectional.centerStart,
              ),
              child: Text(
                'Reply to ${author.name}',
                style: DemoText.bodySmall.copyWith(color: Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 14),
          const Icon(Icons.favorite_border_rounded, color: Colors.white),
          const SizedBox(width: 4),
        ],
      );
}

class _ReplySheet extends StatelessWidget {
  const _ReplySheet({required this.name});

  final String name;

  static const _quick = ['Wow', 'Take me with you', 'Where is this?'];

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Reply to $name',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final text in _quick)
                    ActionChip(
                      label: Text(text),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                autofocus: true,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => Navigator.of(context).pop(),
                decoration: const InputDecoration(hintText: 'Message'),
              ),
              const SafeArea(top: false, child: SizedBox.shrink()),
            ],
          ),
        ),
      );
}
