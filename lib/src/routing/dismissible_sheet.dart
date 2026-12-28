part of '../dismissible_page.dart';

/// A modal sheet that is dragged away to close, also from a list in it.
///
/// Give it to a [Navigator] with pages, such as in the `pageBuilder` of a
/// router package. [DismissibleContextExt.showDismissibleSheet] opens the
/// same sheet without one.
///
/// It is a bottom sheet, unless [side] puts it elsewhere. The sheet is as large
/// as its content, up to [DismissibleSheetStyle.maxExtentFactor] of the screen, or has the sizes given
/// as [detents]. It stays above the keyboard. It paints no surface: wrap the
/// content in a `Material` or a [ColoredBox].
///
/// A swipe and a tap on the barrier respect a [PopScope] in the sheet, like
/// the back button does. They also leave a sheet open that is the only route of
/// its navigator. To close it from code with a result, use
/// [DismissibleContextExt.closeDismissibleSheet], or
/// [DismissibleContextExt.maybeCloseDismissibleSheet] to respect a [PopScope].
class DismissibleSheetPage<T> extends Page<T> {
  /// Creates a sheet page.
  const DismissibleSheetPage({
    required this.builder,
    this.side = DismissiblePageSide.down,
    this.detents,
    this.initialDetent,
    this.sheetController,
    this.style = const DismissibleSheetStyle(),
    this.enableDrag = true,
    this.dismissKeyboardOnDrag = false,
    this.enableHeroes = false,
    this.gesture = const DismissiblePageGesture.sheet(),
    this.motion = const DismissiblePageMotion.sheet(),
    this.barrierDismissible = true,
    this.semanticLabel,
    this.transitionDuration = _kSheetEnterDuration,
    this.reverseTransitionDuration = _kSheetExitDuration,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
    super.canPop,
    super.onPopInvoked,
  });

  /// Builds the content of the sheet.
  final DismissibleSheetBuilder builder;

  /// Where the sheet is, and the side it leaves to. `start` and `end` follow
  /// [Directionality].
  final DismissiblePageSide side;

  /// The sizes at which the sheet rests, in any order. Without them it is as
  /// large as its content.
  ///
  /// The sheet is laid out at its largest detent and moved out of the screen to
  /// show less, so its end is only visible there. A drag first opens the sheet,
  /// and then scrolls a list in it, which has to use the `controller` given to
  /// [builder]. A flick moves it by one detent, and it closes from its smallest
  /// one.
  final List<DismissibleSheetDetent>? detents;

  /// The detent at which the sheet opens, the smallest one by default.
  final DismissibleSheetDetent? initialDetent;

  /// Moves the sheet from code, and follows it.
  final DismissibleSheetController? sheetController;

  /// How large the sheet gets, and how it and the page behind it look.
  final DismissibleSheetStyle style;

  /// Whether the sheet can be dragged, also from a list in it. Without it, the
  /// barrier, the back button and code still close the sheet. With [detents],
  /// what a small one hides is then added to [MediaQueryData.padding], so that
  /// a list without a padding of its own can still show its end.
  final bool enableDrag;

  /// Whether the keyboard closes when the sheet starts to move with a drag.
  ///
  /// A bottom sheet stays with the finger meanwhile, and moves down to where the
  /// keyboard was once it is released. Set [DismissibleSheetStyle.edgeColor], or
  /// what is behind the sheet shows there until then.
  final bool dismissKeyboardOnDrag;

  /// Whether a [Hero] flies between the page below and the sheet.
  ///
  /// Flutter only flies heroes between [PageRoute]s, so the sheet then becomes
  /// one instead of a [PopupRoute]. A `RouteObserver<PageRoute>`, which analytics
  /// packages often use, counts such a sheet as a page. Read when the sheet
  /// opens.
  final bool enableHeroes;

  /// What counts as a dismissing drag. Thresholds are fractions of the size
  /// of the sheet at its smallest detent, 0.35 by default. To change only some
  /// values, use [DismissiblePageGesture.sheet], which has the defaults of a
  /// sheet instead of those of a page.
  final DismissiblePageGesture gesture;

  /// How a released sheet moves. To change only some values, use
  /// [DismissiblePageMotion.sheet], which has the defaults of a sheet.
  /// [DismissiblePageMotion.continueOnDismiss] is always on.
  ///
  /// A spring can take the sheet past its smaller [detents], but not past its
  /// largest size, unless it floats with a [DismissibleSheetStyle.margin].
  final DismissiblePageMotion motion;

  /// Whether a tap outside the sheet closes it. One right after it starts to open
  /// does not: that can be the second tap of a double tap.
  final bool barrierDismissible;

  /// The label screen readers announce for the sheet, also when it opens. With
  /// it, they can step through the [detents] too.
  final String? semanticLabel;

  /// How long the sheet takes to open.
  final Duration transitionDuration;

  /// How long the sheet takes to close with [Navigator.pop].
  final Duration reverseTransitionDuration;

  _SheetOptions get _common => _SheetOptions(
        builder: builder,
        side: side,
        detents: detents,
        initialDetent: initialDetent,
        controller: sheetController,
        style: style,
        enableDrag: enableDrag,
        dismissKeyboardOnDrag: dismissKeyboardOnDrag,
        gesture: gesture,
        motion: motion,
        semanticLabel: semanticLabel,
      );

  @override
  Route<T> createRoute(BuildContext context) => _createRoute(this);

  Route<T> _createRoute(RouteSettings? settings) {
    assert(_SheetOptions.debugCheck(detents, initialDetent));
    return enableHeroes
        ? _HeroSheetRoute<T>(this, settings)
        : _PopupSheetRoute<T>(this, settings);
  }
}

class _PopupSheetRoute<T> extends PopupRoute<T> with _SheetRoute<T> {
  _PopupSheetRoute(this._initialOptions, RouteSettings? settings)
      : super(settings: settings);

  @override
  final DismissibleSheetPage<T> _initialOptions;
}

class _HeroSheetRoute<T> extends PageRoute<T> with _SheetRoute<T> {
  _HeroSheetRoute(this._initialOptions, RouteSettings? settings)
      : super(settings: settings);

  @override
  final DismissibleSheetPage<T> _initialOptions;

  @override
  bool get opaque => false;

  @override
  bool get maintainState => true;

  // Otherwise the page below stays where it is, as below a popup, and does not
  // run a transition of its own.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      delegatedTransition != null;
}

/// The sheet itself, for both kinds of routes.
mixin _SheetRoute<T> on ModalRoute<T> {
  DismissibleSheetPage<T> get _initialOptions;

  // A navigator with pages can replace the page while the route is open.
  DismissibleSheetPage<T> get _options {
    final settings = this.settings;
    return settings is DismissibleSheetPage<T> ? settings : _initialOptions;
  }

  @override
  Color get barrierColor => _options.style.barrierColor;

  @override
  bool get barrierDismissible => _options.barrierDismissible;

  @override
  String? get barrierLabel => _options.style.barrierLabel;

  @override
  Duration get transitionDuration => _options.transitionDuration;

  @override
  Duration get reverseTransitionDuration => _options.reverseTransitionDuration;

  final GlobalKey<_SheetViewState> _viewKey = GlobalKey();

  // How far the sheet was dragged away, for the barrier, and how much the page
  // behind makes room for it, both from 0 to 1. Apart, so that a drag between
  // two detents only rebuilds what follows it.
  final ValueNotifier<double> _dismissed = ValueNotifier(0);
  //
  // Which detent the sheet opens at is only known after its first layout. Until
  // then the page keeps its size, or it would flash without a transition.
  late final ValueNotifier<double> _expanded =
      ValueNotifier((_options.detents?.length ?? 1) > 1 ? 0 : 1);
  bool _isDisposed = false;

  // How far out the transition has the sheet, from 0 to 1.
  double get _slide => 1 - _curved.value;

  // A transition that turns around halfway stays on its curve, or the sheet
  // would jump.
  late final CurvedAnimation _curved;

  @override
  void install() {
    super.install();
    _curved = CurvedAnimation(
      parent: animation!,
      curve: _kSheetCurve,
      // The same curve in time, as the animation then runs backwards.
      reverseCurve: _kSheetCurve.flipped,
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _curved.dispose();
    _dismissed.dispose();
    _expanded.dispose();
    super.dispose();
  }

  // Like the set of [ModalRoute], which is private.
  final _popEntries = <PopEntry<Object?>>{};

  @override
  void registerPopEntry(PopEntry<Object?> popEntry) {
    _popEntries.add(popEntry);
    super.registerPopEntry(popEntry);
  }

  @override
  void unregisterPopEntry(PopEntry<Object?> popEntry) {
    _popEntries.remove(popEntry);
    super.unregisterPopEntry(popEntry);
  }

  // Whether [entry] only blocks a pop to go back a step in a navigator of the
  // content, and that step doesn't block it either.
  static bool _isStep(PopEntry<Object?> entry) {
    if (entry.canPopNotifier.value || entry is! State) return false;
    final context = (entry as State).context;
    var isHandler = false;
    context.visitAncestorElements((parent) {
      isHandler = parent.widget is NavigatorPopHandler;
      return false;
    });
    if (!isHandler) return false;
    NavigatorState? steps;
    void find(Element element) {
      if (steps != null) return;
      if (element case StatefulElement(:final NavigatorState state)) {
        steps = state;
      } else {
        element.visitChildElements(find);
      }
    }

    context.visitChildElements(find);
    Route<Object?>? step;
    // This only looks at the first route, and pops nothing.
    steps?.popUntil((route) {
      step = route;
      return true;
    });
    return step != null && step!.popDisposition != RoutePopDisposition.doNotPop;
  }

  // A swipe does what the back button does. A PopScope that blocks it is told
  // about it, so it can ask for a confirmation, and a local history entry goes
  // before the sheet.
  //
  // Only the back button goes back a step in a navigator of the content. A swipe
  // moves the whole sheet, so that is what leaves.
  bool _mayLeave({bool isBack = false, Object? result}) {
    if (popDisposition == RoutePopDisposition.doNotPop) {
      final page = settings;
      final steps = {if (!isBack) ..._popEntries.where(_isStep)};
      final isBlocked = steps.isEmpty ||
          page is Page && !page.canPop ||
          _popEntries.any(
            (entry) => !entry.canPopNotifier.value && !steps.contains(entry),
          );
      if (isBlocked) {
        for (final entry in _popEntries.difference(steps)) {
          entry.onPopInvokedWithResult(false, result);
        }
        if (page is Page) page.onPopInvoked(false, result);
        return false;
      }
    }
    // A route with a page can't be removed from below another one.
    if (!isCurrent) return settings is! Page;
    if (willHandlePopInternally) {
      navigator?.pop();
      return false;
    }
    // Without a route below, the navigator would be left empty.
    return !isFirst;
  }

  void _startLeaving() {
    // The route has to stay until the sheet is off-screen. A transition that is
    // reversed halfway takes half of its duration, so that is made up for.
    final duration =
        _viewKey.currentState?._arbiter?.exitDuration ?? _kDismissDuration;
    controller?.reverseDuration = duration * (1 / max(animation!.value, 0.01));
  }

  void _close() {
    final navigator = this.navigator;
    if (navigator == null || !isActive) return;
    if (!isCurrent) {
      navigator.removeRoute(this);
      return;
    }
    navigator.pop();
    // A navigator with pages can refuse the pop, or answer later.
    if (isActive) _comeBack();
  }

  // Whether Android's back gesture is for this sheet. Not when a route around
  // its navigator is covered, or would go back itself.
  bool _mayFollowBack() {
    if (!isCurrent || !popGestureEnabled) return false;
    var context = navigator?.context;
    while (context != null) {
      final outer = ModalRoute.of(context);
      if (outer == null) return true;
      if (!outer.isCurrent || outer.popGestureEnabled) return false;
      context = outer.navigator?.context;
    }
    return true;
  }

  void _goBack() {
    if (isCurrent && _mayLeave(isBack: true)) {
      _close();
    } else {
      _viewKey.currentState?._endBack();
    }
  }

  // The second tap of a double tap on what opens the sheet lands on the barrier,
  // and would close the sheet again. A later one turns the sheet around.
  void _handleBarrierTap() {
    final animation = this.animation!;
    if (animation.status == AnimationStatus.forward &&
        transitionDuration * animation.value < _kDoubleTapGuard) {
      return;
    }
    _viewKey.currentState?._arbiter?.dismiss();
  }

  void _comeBack() {
    controller?.reverseDuration = reverseTransitionDuration;
    _viewKey.currentState?._comeBack();
  }

  /// The blur at [visibility], or null for none, without weak blurs. Impeller
  /// draws those at full resolution, and only shrinks the image from about 6
  /// physical pixels on. On a slow phone, a frame then takes about half as long.
  ///
  /// Instead of a weaker one, the weakest fast blur fades over what is sharp.
  ImageFilter? _blur(double visibility, double pixelRatio) {
    final strongest = _options.style.barrierBlur;
    final sigma = strongest * visibility;
    if (sigma <= 0) return null;
    final least = min(6 / pixelRatio, 3.0);
    if (sigma >= least || strongest < least) {
      return ImageFilter.blur(sigmaX: sigma, sigmaY: sigma);
    }
    // A mix with the sharp image spreads a point as far as a blur of [sigma]
    // does when its share is the ratio of the variances.
    final opacity = pow(sigma / least, 2).toDouble();
    // Less can't be seen.
    if (opacity < 1 / 255) return null;
    return ImageFilter.compose(
      outer: ColorFilter.matrix([
        ...[1, 0, 0, 0, 0],
        ...[0, 1, 0, 0, 0],
        ...[0, 0, 1, 0, 0],
        ...[0, 0, 0, opacity, 0],
      ]),
      inner: ImageFilter.blur(sigmaX: least, sigmaY: least),
    );
  }

  @override
  Widget buildModalBarrier() => ListenableBuilder(
        listenable: Listenable.merge([animation, _dismissed]),
        builder: (context, _) {
          // Heroes keep the route offstage for a frame, with an animation that
          // is complete.
          final visibility = offstage
              ? 0.0
              : animation!.value.clamp(0.0, 1.0) * (1 - _dismissed.value);
          final barrier = ModalBarrier(
            color: barrierColor.withValues(alpha: barrierColor.a * visibility),
            dismissible: barrierDismissible,
            onDismiss: _handleBarrierTap,
            semanticsLabel: barrierLabel,
            barrierSemanticsDismissible: semanticsDismissible,
          );
          if (_options.style.barrierBlur == 0) return barrier;
          final blur = _blur(
            visibility,
            MediaQuery.devicePixelRatioOf(context),
          );
          // Clipped, or it would blur what is around a nested navigator too.
          return ClipRect(
            child: BackdropFilter(
              filter: blur ?? ImageFilter.blur(),
              enabled: blur != null,
              child: barrier,
            ),
          );
        },
      );

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _options.style.scaleBackground &&
              _options.side == DismissiblePageSide.down
          ? _buildBackground
          : null;

  // The page behind keeps this after the sheet is gone.
  Widget _buildBackground(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) =>
      ListenableBuilder(
        listenable: Listenable.merge(
          [secondaryAnimation, if (!_isDisposed) _expanded],
        ),
        builder: (context, child) {
          // Together with the sheet, in both directions.
          // Heroes keep it offstage for a frame, with a complete transition.
          final amount =
              secondaryAnimation.isDismissed || _isDisposed || offstage
                  ? 0.0
                  : _curved.value * _expanded.value;
          final top = MediaQuery.paddingOf(context).top;
          // Behind a route that is not opaque, such as another sheet, are the
          // pages below it, which black would hide.
          final isOpaque = ModalRoute.of(context)?.opaque ?? true;
          return ColoredBox(
            color: amount == 0 || !isOpaque
                ? _kTransparent
                : const Color(0xFF000000),
            child: Transform(
              alignment: Alignment.topCenter,
              transform: Matrix4.diagonal3Values(
                1 - _kBackgroundScale * amount,
                1 - _kBackgroundScale * amount,
                1,
              )..setTranslationRaw(0, top * amount, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(
                  _kBackgroundRadius * amount,
                ),
                clipBehavior: amount == 0 ? Clip.none : Clip.antiAlias,
                child: child,
              ),
            ),
          );
        },
        child: child,
      );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) =>
      Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: _SheetView(
          key: _viewKey,
          options: _options._common,
          transition: animation,
          slide: () => _slide,
          isOffstage: () => offstage,
          onDismissed: _close,
          onWillDismiss: _mayLeave,
          onDismissStart: _startLeaving,
          onBackStart: _mayFollowBack,
          onBackCommit: _goBack,
          onMove: (dismissed, expanded) {
            _dismissed.value = dismissed;
            _expanded.value = (1 - dismissed) * expanded;
          },
        ),
      );
}
