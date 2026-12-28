import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/scenarios/demo_data.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:dismissible_page_example/demo/widgets/demo_image.dart';
import 'package:material_ui/material_ui.dart';

/// Full-screen videos. The video gets smaller to make room for its comments, and
/// grows back while they are dragged away.
class ShortVideoPage extends StatefulWidget {
  const ShortVideoPage({super.key});

  @override
  State<ShortVideoPage> createState() => _ShortVideoPageState();
}

class _ShortVideoPageState extends State<ShortVideoPage> {
  static const _half = DismissibleSheetDetent.fraction(0.62);
  static const _full = DismissibleSheetDetent.fraction(0.92);

  final _sheet = DismissibleSheetController();

  // The transition of the open sheet.
  final _transition = ValueNotifier<Animation<double>?>(null);

  @override
  void dispose() {
    _transition.dispose();
    _sheet.dispose();
    super.dispose();
  }

  Future<void> _showComments() => context.showDismissibleSheet<void>(
        sheetController: _sheet,
        detents: const [_half, _full],
        semanticLabel: 'Comments',
        style: const DismissibleSheetStyle(
          barrierColor: Color(0x00000000),
          barrierLabel: 'Close comments',
          edgeColor: Colors.white,
        ),
        builder: (context, controller) => _SheetTransition(
          transition: _transition,
          child: CommentsSheet(controller: controller),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        // The keyboard is for the comments, which move above it by themselves.
        resizeToAvoidBottomInset: false,
        body: ValueListenableBuilder(
          valueListenable: _transition,
          builder: (context, transition, _) => LayoutBuilder(
            builder: (context, constraints) => ListenableBuilder(
              listenable: Listenable.merge([_sheet, transition]),
              builder: (context, child) => _VideoFrame(
                covered: _coveredHeight(transition, constraints.maxHeight) +
                    MediaQuery.viewInsetsOf(context).bottom,
                child: child!,
              ),
              child: SizedBox(
                height: constraints.maxHeight,
                child: PageView(
                  scrollDirection: Axis.vertical,
                  children: [
                    for (final clip in demoClips)
                      _Clip(clip: clip, onComments: _showComments),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  /// How much of the screen the sheet covers right now.
  double _coveredHeight(Animation<double>? transition, double height) {
    if (transition == null || !_sheet.isAttached) return 0;
    final extent = _sheet.extent;
    // A sheet that is swiped away moves by itself, not with its transition.
    final isSwipedAway = extent < height * 0.62 - 1;
    if (isSwipedAway) return extent;
    final curve = transition.status == AnimationStatus.reverse
        ? Curves.easeInCubic
        : Curves.easeOutCubic;
    return extent * curve.transform(transition.value);
  }
}

/// Tells the page which transition its sheet has.
class _SheetTransition extends StatefulWidget {
  const _SheetTransition({required this.transition, required this.child});

  final ValueNotifier<Animation<double>?> transition;
  final Widget child;

  @override
  State<_SheetTransition> createState() => _SheetTransitionState();
}

class _SheetTransitionState extends State<_SheetTransition> {
  Animation<double>? _animation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animation = ModalRoute.of(context)?.animation;
    if (animation == _animation) return;
    _animation = animation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.transition.value = animation;
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Scales the video into what the sheet leaves free.
class _VideoFrame extends StatelessWidget {
  const _VideoFrame({required this.covered, required this.child});

  final double covered;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final height = constraints.maxHeight;
          final openness = (covered / (height * 0.62)).clamp(0.0, 1.0);
          final top = MediaQuery.paddingOf(context).top * openness;
          final free = height - covered - top - 10 * openness;
          final scale = (free / height).clamp(0.0, 1.0);
          return Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.diagonal3Values(scale, scale, 1)
              ..setTranslationRaw(0, top, 0),
            child: Opacity(
              // Gone before it is too small to be a video.
              opacity: ((scale - 0.08) * 8).clamp(0.0, 1.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(
                  scale == 0 ? 0 : 16 * openness / scale,
                ),
                clipBehavior: openness == 0 ? Clip.none : Clip.antiAlias,
                child: child,
              ),
            ),
          );
        },
      );
}

class _Clip extends StatefulWidget {
  const _Clip({required this.clip, required this.onComments});

  final DemoClip clip;
  final VoidCallback onComments;

  @override
  State<_Clip> createState() => _ClipState();
}

class _ClipState extends State<_Clip> with SingleTickerProviderStateMixin {
  late final _camera = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat(reverse: true);
  bool _isLiked = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _togglePlaying() => setState(
        () => _camera.isAnimating
            ? _camera.stop()
            : _camera.repeat(reverse: true),
      );

  @override
  Widget build(BuildContext context) {
    final clip = widget.clip;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: _togglePlaying,
            child: ScaleTransition(
              scale: _camera.drive(Tween(begin: 1.02, end: 1.28)),
              alignment: const Alignment(0.2, -0.4),
              child: DemoImage(clip.photo.asset),
            ),
          ),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.18, 0.6, 1],
                  colors: [
                    Color(0x66000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0xb3000000),
                  ],
                ),
              ),
            ),
          ),
          if (!_camera.isAnimating)
            const IgnorePointer(
              child: Icon(
                Icons.play_arrow_rounded,
                color: Colors.white70,
                size: 88,
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).pop(),
                        color: Colors.white,
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      ),
                      Expanded(
                        child: Text(
                          'For you',
                          textAlign: TextAlign.center,
                          style: DemoText.lead.copyWith(color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: _buildCaption(clip)),
                      const SizedBox(width: 12),
                      _buildButtons(clip),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCaption(DemoClip clip) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            clip.author,
            style: DemoText.bodyStrong.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            clip.caption,
            style: DemoText.bodySmall.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.music_note_rounded,
                color: Colors.white70,
                size: 14,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  clip.sound,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DemoText.label.copyWith(color: Colors.white70),
                ),
              ),
            ],
          ),
        ],
      );

  Widget _buildButtons(DemoClip clip) => Column(
        children: [
          _ClipButton(
            icon: Icons.favorite_rounded,
            label: clip.likes,
            tooltip: 'Like',
            color: _isLiked ? const Color(0xffff3b5c) : Colors.white,
            onPressed: () => setState(() => _isLiked = !_isLiked),
          ),
          _ClipButton(
            icon: Icons.mode_comment_rounded,
            label: '1,204',
            tooltip: 'Comments',
            onPressed: widget.onComments,
          ),
          const _ClipButton(
            icon: Icons.bookmark_rounded,
            label: '3,118',
            tooltip: 'Save',
          ),
          const _ClipButton(
            icon: Icons.reply_rounded,
            label: 'Share',
            tooltip: 'Share',
          ),
        ],
      );
}

class _ClipButton extends StatelessWidget {
  const _ClipButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    this.color = Colors.white,
    this.onPressed,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          children: [
            IconButton(
              tooltip: tooltip,
              onPressed: onPressed,
              color: color,
              disabledColor: color,
              icon: Icon(icon, size: 32),
            ),
            Text(label, style: DemoText.micro.copyWith(color: Colors.white)),
          ],
        ),
      );
}

/// A long list with a field that stays above the keyboard at any detent.
class CommentsSheet extends StatefulWidget {
  const CommentsSheet({required this.controller, super.key});

  final ScrollController controller;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  static const _colors = [
    Color(0xff7b5cff),
    Color(0xff2ec4b6),
    Color(0xffff7a59),
    Color(0xffff5c8a),
    Color(0xff0a84ff),
  ];

  final _field = TextEditingController();
  final _comments = [...demoComments, ...demoComments, ...demoComments];

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _send() {
    final text = _field.text.trim();
    if (text.isEmpty) return;
    setState(() => _comments.insert(0, ('you', text, 'now')));
    _field.clear();
    widget.controller.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) => SheetDemoTheme(
        child: Material(
          color: Colors.white,
          child: Stack(
            children: [
              Column(
                children: [
                  const SheetHandle(),
                  const Text('Comments', style: DemoText.lead),
                  const SizedBox(height: 6),
                  Expanded(
                    child: ListView.builder(
                      controller: widget.controller,
                      padding: const EdgeInsets.only(bottom: 100),
                      itemCount: _comments.length,
                      itemBuilder: (context, index) =>
                          _buildComment(_comments[index]),
                    ),
                  ),
                ],
              ),
              // The end of the sheet is off-screen while it is half open, and
              // this is not.
              DismissibleSheetVisibleArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: _buildField(),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildComment((String, String, String) comment) {
    final (name, text, time) = comment;
    final color = _colors[name.length % _colors.length];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withValues(alpha: 0.16),
            child: Text(
              name[0].toUpperCase(),
              style: DemoText.plainBold.copyWith(color: color, fontSize: 14),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$name  $time',
                  style: DemoText.label.copyWith(color: Colors.black54),
                ),
                const SizedBox(height: 1),
                Text(text, style: DemoText.bodySmall),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 12, top: 8),
            child: Icon(
              Icons.favorite_border_rounded,
              size: 17,
              color: Colors.black38,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField() => DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0x14000000))),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _field,
                    style: DemoText.bodySmall,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Add a comment',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Send',
                  onPressed: _send,
                  icon: const Icon(Icons.arrow_circle_up_rounded, size: 30),
                ),
              ],
            ),
          ),
        ),
      );
}
