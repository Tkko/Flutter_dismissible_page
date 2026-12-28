part of '../dismissible_page.dart';

/// A [TransparentRoute] for a [Navigator] with pages, such as the `pageBuilder`
/// of a router package.
class TransparentPage<T> extends Page<T> {
  /// Creates a page for a [TransparentRoute].
  const TransparentPage({
    required this.child,
    this.backgroundColor = _kTransparent,
    this.transitionDuration = _transitionDuration,
    this.reverseTransitionDuration = _transitionDuration,
    this.maintainState = true,
    this.fullscreenDialog = true,
    this.barrierDismissible = true,
    this.opaque = false,
    this.transitionBuilder = _fadeTransition,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
    super.canPop,
    super.onPopInvoked,
  });

  /// The content of the page, usually a [DismissiblePage].
  final Widget child;

  /// See [TransparentRoute.backgroundColor].
  final Color backgroundColor;

  /// See [TransparentRoute.transitionDuration].
  final Duration transitionDuration;

  /// See [TransparentRoute.reverseTransitionDuration].
  final Duration reverseTransitionDuration;

  /// See [TransparentRoute.maintainState].
  final bool maintainState;

  /// See [TransparentRoute.fullscreenDialog].
  final bool fullscreenDialog;

  /// See [TransparentRoute.barrierDismissible].
  final bool barrierDismissible;

  /// See [TransparentRoute.opaque].
  final bool opaque;

  /// See [TransparentRoute.transitionBuilder].
  final TransparentRouteTransitionsBuilder transitionBuilder;

  @override
  Route<T> createRoute(BuildContext context) =>
      _PageBasedTransparentRoute<T>(this);
}

// Reads everything from the page, which the navigator can replace while the
// route is open.
class _PageBasedTransparentRoute<T> extends TransparentRoute<T> {
  _PageBasedTransparentRoute(TransparentPage<T> page)
      : super(builder: (_) => page.child, settings: page);

  TransparentPage<T> get _page => settings as TransparentPage<T>;

  @override
  WidgetBuilder get builder => (_) => _page.child;

  @override
  Color get backgroundColor => _page.backgroundColor;

  @override
  Duration get transitionDuration => _page.transitionDuration;

  @override
  Duration get reverseTransitionDuration => _page.reverseTransitionDuration;

  @override
  bool get maintainState => _page.maintainState;

  @override
  bool get fullscreenDialog => _page.fullscreenDialog;

  @override
  bool get barrierDismissible => _page.barrierDismissible;

  @override
  bool get opaque => _page.opaque;

  @override
  TransparentRouteTransitionsBuilder get transitionBuilder =>
      _page.transitionBuilder;
}
