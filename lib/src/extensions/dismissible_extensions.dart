part of '../dismissible_page.dart';

/// BuildContext Helper methods
extension DismissibleContextExt on BuildContext {
  /// Pushes [page] in a [TransparentRoute], so the route below stays visible.
  ///
  /// [settings] names the route, for example for [Navigator.popUntil] or
  /// navigator observers.
  Future<T?> pushTransparentRoute<T>(
    Widget page, {
    RouteSettings? settings,
    Color backgroundColor = _kTransparent,
    Duration transitionDuration = _transitionDuration,
    Duration reverseTransitionDuration = _transitionDuration,
    bool rootNavigator = false,
    bool barrierDismissible = true,
    bool opaque = false,
    TransparentRouteTransitionsBuilder transitionBuilder = _fadeTransition,
  }) {
    return Navigator.of(this, rootNavigator: rootNavigator).push(
      TransparentRoute<T>(
        builder: (_) => page,
        settings: settings,
        backgroundColor: backgroundColor,
        transitionDuration: transitionDuration,
        reverseTransitionDuration: reverseTransitionDuration,
        barrierDismissible: barrierDismissible,
        opaque: opaque,
        transitionBuilder: transitionBuilder,
      ),
    );
  }
}
