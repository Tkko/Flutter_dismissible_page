part of '../dismissible_page.dart';

/// Builds the content of a bottom sheet. Give `controller` to the scrollable
/// in it, so that a pull from its top moves the sheet.
typedef DismissibleBottomSheetBuilder = Widget Function(
  BuildContext context,
  DismissiblePageScrollController controller,
);

/// A modal bottom sheet that is dragged down to close, also from a list in it.
///
/// The sheet is as tall as its content, up to [maxHeightFactor] of the screen,
/// and stays above the keyboard. It paints no surface: wrap the content in a
/// `Material` or a [ColoredBox].
///
/// A swipe and a tap on the barrier respect a [PopScope] in the sheet, like
/// the back button does. To close it from code with a result, use
/// [Navigator.pop].
///
/// [DismissibleContextExt.showDismissibleBottomSheet] pushes one for you.
class DismissibleBottomSheetRoute<T> extends PopupRoute<T> {
  /// Creates a bottom sheet route.
  DismissibleBottomSheetRoute({
    required this.builder,
    this.maxHeightFactor = 0.9,
    this.maxWidth = 640,
    this.borderRadius = _kSheetRadius,
    this.gesture = _kSheetGesture,
    this.motion = const DismissiblePageMotion(),
    this.barrierColor = _kSheetBarrierColor,
    this.barrierDismissible = true,
    this.barrierLabel,
    this.semanticLabel,
    this.transitionDuration = _transitionDuration,
    this.reverseTransitionDuration = _transitionDuration,
    super.settings,
  })  : assert(
          maxHeightFactor > 0 && maxHeightFactor <= 1,
          'maxHeightFactor must be greater than 0.0 and at most 1.0',
        ),
        assert(maxWidth > 0, 'maxWidth must be greater than 0');

  /// Builds the content of the sheet.
  final DismissibleBottomSheetBuilder builder;

  /// The tallest the sheet can get, as a fraction of the height of its
  /// navigator. It never covers the status bar.
  final double maxHeightFactor;

  /// The widest the sheet can get. It is centered on a wider screen.
  final double maxWidth;

  /// The corners the sheet is clipped to.
  final BorderRadius borderRadius;

  /// What counts as a dismissing drag. Thresholds are fractions of the height
  /// of the sheet, 0.35 by default.
  final DismissiblePageGesture gesture;

  /// How a released sheet moves. [DismissiblePageMotion.continueOnDismiss] is
  /// always on.
  final DismissiblePageMotion motion;

  /// The color behind the sheet. It fades as the sheet is dragged away.
  @override
  final Color barrierColor;

  /// Whether a tap outside the sheet closes it.
  @override
  final bool barrierDismissible;

  /// The label screen readers announce for the barrier.
  @override
  final String? barrierLabel;

  /// The label screen readers announce for the sheet.
  final String? semanticLabel;

  @override
  final Duration transitionDuration;

  @override
  final Duration reverseTransitionDuration;

  // Inside the page, to reach it from the barrier.
  final GlobalKey _contentKey = GlobalKey();

  // How far the sheet was dragged, as a fraction of its height.
  final ValueNotifier<double> _dragProgress = ValueNotifier(0);

  // Where the transition was when the sheet started leaving by itself. From
  // then on the page moves it, and the transition must not move it as well.
  double? _leavingFrom;

  // The part of its height the sheet is below its place in the transition.
  double get _slide =>
      _leavingFrom ??
      1 -
          (animation!.status == AnimationStatus.reverse
                  ? Curves.easeInCubic
                  : Curves.easeOutCubic)
              .transform(animation!.value);

  @override
  void dispose() {
    _dragProgress.dispose();
    super.dispose();
  }

  // A PopScope that blocks the back button blocks a swipe too, and is told
  // about it, so it can ask for a confirmation.
  bool _mayLeave() {
    if (popDisposition != RoutePopDisposition.doNotPop) return true;
    onPopInvokedWithResult(false, null);
    return false;
  }

  void _startLeaving() {
    _leavingFrom = _slide;
    // The route has to stay until the sheet is off-screen. A transition that is
    // reversed halfway takes half of its duration, so that is made up for.
    final exit = motion.exit;
    final duration =
        exit is DismissiblePageCurveExit ? exit.duration : _kDismissDuration;
    controller?.reverseDuration = duration * (1 / max(animation!.value, 0.01));
  }

  void _close() {
    final navigator = this.navigator;
    if (navigator == null || !isActive) return;
    // A pop would close what is on top of the sheet, or a local history entry
    // in it.
    if (isCurrent && !willHandlePopInternally) {
      navigator.pop();
    } else {
      navigator.removeRoute(this);
    }
  }

  void _dismissFromBarrier() {
    final context = _contentKey.currentContext;
    if (context != null) DismissiblePage.dismiss(context);
  }

  @override
  Widget buildModalBarrier() => ListenableBuilder(
        listenable: Listenable.merge([animation, _dragProgress]),
        builder: (context, _) => ModalBarrier(
          color: barrierColor.withValues(
            alpha: barrierColor.a *
                animation!.value.clamp(0.0, 1.0) *
                (1 - _dragProgress.value),
          ),
          dismissible: barrierDismissible,
          onDismiss: _dismissFromBarrier,
          semanticsLabel: barrierLabel,
          barrierSemanticsDismissible: semanticsDismissible,
        ),
      );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final sheet = AnimatedBuilder(
      animation: animation,
      builder: (context, child) => FractionalTranslation(
        translation: Offset(0, _slide),
        child: child,
      ),
      child: DismissiblePage.builder(
        onDismissed: _close,
        onWillDismiss: _mayLeave,
        onDismissStart: _startLeaving,
        onDragUpdate: (details) => _dragProgress.value = details.progress,
        direction: DismissiblePageDismissDirection.down,
        background: const DismissiblePageBackground.none(),
        borderRadius: const DismissiblePageRadius.none(),
        gesture: gesture,
        // The sheet sticks to the finger, and its progress is the fraction of
        // its height that it moved.
        transform: const DismissiblePageTransform(
          dragSensitivity: 1,
          minScale: 1,
          maxTransformValue: 1,
        ),
        motion: DismissiblePageMotion(
          rebound: motion.rebound,
          exit: motion.exit,
          continueOnDismiss: true,
          thresholdHaptics: motion.thresholdHaptics,
        ),
        semanticLabel: semanticLabel,
        builder: (context, controller) => ClipRRect(
          borderRadius: borderRadius,
          child: Builder(
            key: _contentKey,
            builder: (context) => builder(context, controller),
          ),
        ),
      ),
    );

    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final keyboard = MediaQuery.viewInsetsOf(context).bottom;
          final statusBar = MediaQuery.paddingOf(context).top;
          final height = constraints.maxHeight;
          return Padding(
            padding: EdgeInsets.only(bottom: keyboard),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: min(maxWidth, constraints.maxWidth),
                  maxWidth: min(maxWidth, constraints.maxWidth),
                  maxHeight: max(
                    0,
                    min(
                      height * maxHeightFactor,
                      height - keyboard - statusBar,
                    ),
                  ),
                ),
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: Builder(
                    builder: (context) => MediaQuery.removeViewInsets(
                      context: context,
                      removeBottom: true,
                      child: sheet,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
