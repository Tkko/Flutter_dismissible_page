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

  /// Shows a modal bottom sheet that is dragged down to close, also from a
  /// scrollable in it that uses the `controller` given to [builder].
  ///
  /// Completes with the value given to [Navigator.pop], or null when the sheet
  /// is swiped away or its barrier is tapped. See
  /// [DismissibleBottomSheetRoute] for the parameters.
  Future<T?> showDismissibleBottomSheet<T>({
    required DismissibleBottomSheetBuilder builder,
    double maxHeightFactor = 0.9,
    double maxWidth = 640,
    BorderRadius borderRadius = _kSheetRadius,
    DismissiblePageGesture gesture = _kSheetGesture,
    DismissiblePageMotion motion = const DismissiblePageMotion(),
    Color barrierColor = _kSheetBarrierColor,
    bool barrierDismissible = true,
    String? barrierLabel,
    String? semanticLabel,
    Duration transitionDuration = _transitionDuration,
    Duration reverseTransitionDuration = _transitionDuration,
    RouteSettings? settings,
    bool rootNavigator = false,
  }) {
    final navigator = Navigator.of(this, rootNavigator: rootNavigator);
    // Themes between here and the navigator apply to the sheet too.
    final themes = InheritedTheme.capture(from: this, to: navigator.context);
    return navigator.push(
      DismissibleBottomSheetRoute<T>(
        builder: (_, controller) => themes.wrap(
          Builder(builder: (context) => builder(context, controller)),
        ),
        maxHeightFactor: maxHeightFactor,
        maxWidth: maxWidth,
        borderRadius: borderRadius,
        gesture: gesture,
        motion: motion,
        barrierColor: barrierColor,
        barrierDismissible: barrierDismissible,
        barrierLabel: barrierLabel,
        semanticLabel: semanticLabel,
        transitionDuration: transitionDuration,
        reverseTransitionDuration: reverseTransitionDuration,
        settings: settings,
      ),
    );
  }
}
