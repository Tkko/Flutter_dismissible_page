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
    DismissibleSheetStyle style = const DismissibleSheetStyle(),
    bool enableDrag = true,
    bool dismissKeyboardOnDrag = false,
    bool enableHeroes = false,
    DismissiblePageGesture gesture = const DismissiblePageGesture.sheet(),
    DismissiblePageMotion motion = const DismissiblePageMotion.sheet(),
    bool barrierDismissible = true,
    String? semanticLabel,
    Duration transitionDuration = _kSheetEnterDuration,
    Duration reverseTransitionDuration = _kSheetExitDuration,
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
        style: style,
        enableDrag: enableDrag,
        dismissKeyboardOnDrag: dismissKeyboardOnDrag,
        enableHeroes: enableHeroes,
        gesture: gesture,
        motion: motion,
        barrierDismissible: barrierDismissible,
        semanticLabel: semanticLabel,
        transitionDuration: transitionDuration,
        reverseTransitionDuration: reverseTransitionDuration,
      )._createRoute(settings),
    );
  }

  /// Closes the modal sheet around this context with [result], and returns
  /// whether that worked.
  ///
  /// Unlike [Navigator.pop], it never closes anything else, such as the page
  /// below when a button is tapped twice, or when the user closes the sheet
  /// during an `await`. It does nothing when the sheet is closing already, is
  /// below another route, or when this context is no longer [mounted].
  ///
  /// It also closes the whole sheet from a page of a [Navigator] in it, and with
  /// the local history entries that it has. Like [Navigator.pop], it doesn't ask
  /// a [PopScope]: for that, use [maybeCloseDismissibleSheet].
  bool closeDismissibleSheet<T extends Object?>([T? result]) {
    final route = _currentSheet;
    if (route == null) return false;
    final navigator = route.navigator!;
    // Each of these pops only removes an entry, which can also close the sheet.
    while (route.isCurrent && route.willHandlePopInternally) {
      navigator.pop();
    }
    if (!route.isCurrent) return !route.isActive;
    navigator.pop<T>(result);
    return !route.isCurrent;
  }

  /// Closes the modal sheet around this context with [result] if it may be
  /// closed, and returns whether that worked. For a close button.
  ///
  /// It does what a swipe does: a [PopScope] in the sheet can block it, and is
  /// told about it, a local history entry goes before the sheet, and a sheet
  /// that is the only route of its navigator stays.
  ///
  /// Unlike [Navigator.maybePop], it never closes anything else, see
  /// [closeDismissibleSheet].
  bool maybeCloseDismissibleSheet<T extends Object?>([T? result]) {
    final route = _currentSheet;
    if (route == null || !route._mayLeave(result: result)) return false;
    // A PopScope can close the sheet itself when it is told.
    if (!route.isCurrent) return false;
    route.navigator!.pop<T>(result);
    return !route.isCurrent;
  }

  // The route of the modal sheet around this context, if it is on top.
  _SheetRoute<Object?>? get _currentSheet {
    BuildContext? context = this;
    while (context != null && context.mounted) {
      final route = ModalRoute.of(context);
      if (route is _SheetRoute) return route.isCurrent ? route : null;
      context = route?.navigator?.context;
    }
    return null;
  }
}
