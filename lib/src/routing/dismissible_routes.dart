part of '../dismissible_page.dart';

/// Builds the transition of a [TransparentRoute].
typedef TransparentRouteTransitionsBuilder = Widget Function(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
);

Widget _fadeTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) =>
    FadeTransition(opacity: animation, child: child);

/// A page route that keeps the route below visible, so a [DismissiblePage]
/// can reveal it while being dragged away.
///
/// It fades in by default (see [transitionBuilder]) and paints
/// [backgroundColor] behind the page.
/// [DismissibleContextExt.pushTransparentRoute] pushes one for you.
class TransparentRoute<T> extends PageRoute<T> {
  TransparentRoute({
    required this.builder,
    this.backgroundColor = _kTransparent,
    this.transitionDuration = _transitionDuration,
    this.reverseTransitionDuration = _transitionDuration,
    super.settings,
    this.maintainState = true,
    super.fullscreenDialog = true,
    this.barrierDismissible = true,
    this.opaque = false,
    this.transitionBuilder = _fadeTransition,
  });

  /// Builds the primary contents of the route.
  final WidgetBuilder builder;

  /// Whether the route stays in memory while another route covers it.
  @override
  final bool maintainState;

  @override
  final Duration transitionDuration;

  @override
  final Duration reverseTransitionDuration;

  /// The color of the barrier behind the page, transparent by default so the
  /// route below shows through.
  final Color backgroundColor;

  /// Whether tapping the barrier pops the route. It has no visible effect
  /// while [backgroundColor] is transparent, but still intercepts the tap.
  @override
  final bool barrierDismissible;

  /// Whether the route obscures the one below it. When false, the route below
  /// stays visible and is not hidden by the transition.
  @override
  final bool opaque;

  /// Builds the enter and exit transition, a fade by default.
  final TransparentRouteTransitionsBuilder transitionBuilder;

  @override
  Color get barrierColor => backgroundColor;

  @override
  String? get barrierLabel => null;

  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      previousRoute is PageRoute && !fullscreenDialog;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) =>
      Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: builder(context),
      );

  @override
  String get debugLabel => '${super.debugLabel}(${settings.name})';

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      transitionBuilder(context, animation, secondaryAnimation, child);
}
