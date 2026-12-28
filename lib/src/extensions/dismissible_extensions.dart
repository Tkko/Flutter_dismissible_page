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

  /// Shows a modal sheet that is dragged away to close, also from a scrollable
  /// in it that uses the `controller` given to [builder].
  ///
  /// Completes with the value given to [Navigator.pop], or null when the sheet
  /// is swiped away or its barrier is tapped. See
  /// [DismissibleSheetPage] for the parameters.
  Future<T?> showDismissibleSheet<T>({
    required DismissibleSheetBuilder builder,
    DismissiblePageSide side = DismissiblePageSide.down,
    List<DismissibleSheetDetent>? detents,
    DismissibleSheetDetent? initialDetent,
    DismissibleSheetController? sheetController,
    double maxExtentFactor = 0.9,
    double maxWidth = 640,
    BorderRadiusGeometry? borderRadius,
    EdgeInsetsGeometry margin = EdgeInsets.zero,
    bool enableDrag = true,
    bool enableStretch = true,
    bool dismissKeyboardOnDrag = false,
    bool enableHeroes = false,
    DismissiblePageGesture gesture = const DismissiblePageGesture.sheet(),
    DismissiblePageMotion motion = const DismissiblePageMotion(),
    Color barrierColor = _kSheetBarrierColor,
    double barrierBlur = 0,
    bool scaleBackground = false,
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
      DismissibleSheetPage<T>(
        builder: (_, controller) => themes.wrap(
          Builder(builder: (context) => builder(context, controller)),
        ),
        side: side,
        detents: detents,
        initialDetent: initialDetent,
        sheetController: sheetController,
        maxExtentFactor: maxExtentFactor,
        maxWidth: maxWidth,
        borderRadius: borderRadius,
        margin: margin,
        enableDrag: enableDrag,
        enableStretch: enableStretch,
        dismissKeyboardOnDrag: dismissKeyboardOnDrag,
        enableHeroes: enableHeroes,
        gesture: gesture,
        motion: motion,
        barrierColor: barrierColor,
        barrierBlur: barrierBlur,
        scaleBackground: scaleBackground,
        barrierDismissible: barrierDismissible,
        barrierLabel: barrierLabel,
        semanticLabel: semanticLabel,
        transitionDuration: transitionDuration,
        reverseTransitionDuration: reverseTransitionDuration,
      )._createRoute(settings),
    );
  }
}
