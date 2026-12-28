part of '../dismissible_page.dart';

/// Builds the content of a sheet. Give `controller` to the scrollable
/// in it, so that a pull from its top moves the sheet.
typedef DismissibleSheetBuilder = Widget Function(
  BuildContext context,
  DismissiblePageScrollController controller,
);

/// What modal and persistent sheets have in common.
@immutable
class _SheetOptions {
  const _SheetOptions({
    required this.builder,
    required this.side,
    required this.detents,
    required this.initialDetent,
    required this.controller,
    required this.style,
    required this.enableDrag,
    required this.dismissKeyboardOnDrag,
    required this.gesture,
    required this.motion,
    required this.semanticLabel,
    this.canDismiss = true,
  });

  final DismissibleSheetBuilder builder;
  final DismissiblePageSide side;
  final List<DismissibleSheetDetent>? detents;
  final DismissibleSheetDetent? initialDetent;
  final DismissibleSheetController? controller;
  final DismissibleSheetStyle style;
  final bool enableDrag;
  final bool dismissKeyboardOnDrag;
  final DismissiblePageGesture gesture;
  final DismissiblePageMotion motion;
  final String? semanticLabel;
  final bool canDismiss;

  bool get isVertical =>
      side == DismissiblePageSide.up || side == DismissiblePageSide.down;

  static bool debugCheck(
    List<DismissibleSheetDetent>? detents,
    DismissibleSheetDetent? initialDetent,
  ) {
    assert(detents == null || detents.isNotEmpty, 'detents must not be empty');
    assert(
      initialDetent == null || (detents?.contains(initialDetent) ?? false),
      'initialDetent must be one of the detents',
    );
    return true;
  }
}

/// Lays out a sheet at its side of the space it is given, and moves it.
class _SheetView extends StatefulWidget {
  const _SheetView({
    required this.options,
    required this.onDismissed,
    this.onWillDismiss,
    this.onDismissStart,
    this.onExited,
    this.onMove,
    this.onBackStart,
    this.onBackCommit,
    this.collapseOnBack = false,
    this.transition,
    this.slide,
    this.isOffstage,
    super.key,
  });

  final _SheetOptions options;
  final VoidCallback onDismissed;
  final FutureOr<bool> Function()? onWillDismiss;
  final VoidCallback? onDismissStart;
  final VoidCallback? onExited;

  /// Called when the sheet moves, with how far it is dismissed, and how close
  /// it is to its largest detent.
  final void Function(double dismissed, double expanded)? onMove;

  /// Asked when Android's back gesture starts. The sheet follows the gesture if
  /// this returns true, and then calls [onBackCommit] if the user completes it.
  final bool Function()? onBackStart;
  final VoidCallback? onBackCommit;

  /// See [DismissibleSheet.collapseOnBack].
  final bool collapseOnBack;

  /// The transition of a modal sheet, and how far out it currently has it, from
  /// 0.0 to 1.0.
  final Animation<double>? transition;
  final double Function()? slide;

  /// Whether heroes keep a modal sheet offstage. For that frame, its transition
  /// is complete.
  final bool Function()? isOffstage;

  @override
  State<_SheetView> createState() => _SheetViewState();
}

class _SheetViewState extends State<_SheetView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final GlobalKey<_DismissiblePageCoreState> _coreKey = GlobalKey();
  final GlobalKey _contentKey = GlobalKey();
  final FocusNode _focusNode = FocusNode(
    debugLabel: 'DismissibleSheet',
    canRequestFocus: false,
    skipTraversal: true,
  );

  _DismissibleArbiter? get _arbiter => _coreKey.currentState?._arbiter;

  // The part of the margin that leaves with the sheet, see [_layout].
  double _edgeMargin = 0;

  // Where the transition had the sheet when it started to leave by itself. From
  // then on the page moves it, and the transition must not move it as well.
  double? _leavingFrom;

  bool _isKeyboardOpen = false;

  // Whether the open keyboard is for a route on top of the sheet, which then
  // stays where it is. Until it closes, or the sheet gets the focus: the route
  // can go before its keyboard does.
  bool _isKeyboardOfOther = false;
  double _keyboard = 0;

  // Whether a route is on top of the sheet, or of a navigator that it is in.
  bool get _isCovered {
    BuildContext? context = this.context;
    while (context != null) {
      final route = ModalRoute.of(context);
      if (route == null) return false;
      if (!route.isCurrent) return true;
      context = route.navigator?.context;
    }
    return false;
  }

  // A Scaffold can already have made room for the keyboard, so this asks the
  // view.
  double get _viewKeyboard {
    final view = View.maybeOf(context);
    return view == null ? 0 : view.viewInsets.bottom / view.devicePixelRatio;
  }

  // The body of a Scaffold with a bar at the bottom keeps its size while the
  // keyboard is not higher than that, so nothing else tells the sheet.
  @override
  void didChangeMetrics() {
    if (_viewKeyboard != _keyboard) setState(() {});
  }

  DismissibleSheetDetent? _detentBeforeKeyboard;

  // The height of the keyboard when a drag of the sheet closed it. Its room is
  // kept until the finger lifts, or the sheet would move by both at once.
  double _heldFrom = 0;

  // How much of the room is still kept, from 1 to 0.
  late final AnimationController _hold;

  double get _held => max(0, _heldFrom - _keyboard) * _hold.value;

  // The space above the keyboard, now and when the drag closed it. A Scaffold
  // with a bar at the bottom only gives back what was above that bar, so this
  // can grow by less than the keyboard shrinks.
  double _room = 0;
  double _heldRoom = 0;

  double get _heldSpace => min(_held, max(0, _room - _heldRoom) * _hold.value);

  void _letGoOfKeyboard([Duration duration = _transitionDuration]) {
    if (_hold.value == 0) return;
    _hold.animateTo(0, duration: duration, curve: Curves.easeOutCubic);
  }

  // How far the back gesture has the sheet, from 0 to 1.
  late final AnimationController _back;

  // Whether a navigator in the sheet has a page to go back to, when it last
  // told. One that is removed does not tell, see [_hasPageToPop].
  bool _canContentPop = false;

  bool get _hasPageToPop {
    var found = false;
    void visit(Element element) {
      if (found) return;
      if (element is StatefulElement && element.state is NavigatorState) {
        final navigator = element.state as NavigatorState;
        Route<dynamic>? top;
        // Pops nothing, and is the only way to get the current route.
        navigator.popUntil((route) {
          top = route;
          return true;
        });
        found = navigator.canPop() ||
            top?.popDisposition == RoutePopDisposition.doNotPop;
      }
      if (!found) element.visitChildren(visit);
    }

    _contentKey.currentContext?.visitChildElements(visit);
    return found;
  }

  @override
  void initState() {
    super.initState();
    _back = AnimationController(vsync: this, duration: _transitionDuration);
    _hold = AnimationController(vsync: this)
      ..addListener(() => setState(() {}));
    WidgetsBinding.instance.addObserver(this);
    // The transition of a route is the same as long as it lives.
    widget.transition?.addListener(_handleTransition);
    widget.options.controller?._attach(this);
  }

  // The arbiter exists once the sheet is laid out. Below an opaque route, that
  // is later than the first frame.
  void _handleArbiterCreated(_DismissibleArbiter arbiter) {
    arbiter.addListener(_handleMove);
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleMove());
  }

  @override
  void didUpdateWidget(_SheetView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controller = widget.options.controller;
    if (controller != oldWidget.options.controller) {
      oldWidget.options.controller?._detach(this);
      controller?._attach(this);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.transition?.removeListener(_handleTransition);
    widget.options.controller?._detach(this);
    _back.dispose();
    _hold.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  double get _extent {
    final size = _arbiter?._layoutSize ?? Size.zero;
    return widget.options.isVertical ? size.height : size.width;
  }

  // How far the sheet is moved out by its drag.
  double get _position {
    final arbiter = _arbiter;
    return arbiter == null ? 0 : _positionOf(arbiter);
  }

  static double _positionOf(_DismissibleArbiter arbiter) =>
      arbiter._sheet?.along(arbiter.offset) ?? 0;

  double get _visibleExtent {
    if (widget.isOffstage?.call() ?? false) return 0;
    final extent = _extent;
    return max(
      0,
      extent - _edgeMargin - _position - extent * _slideFraction,
    );
  }

  // A navigator with pages can move the transition while it builds.
  void _handleTransition() {
    final controller = widget.options.controller;
    if (controller == null) return;
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      controller._notifyAfterFrame();
    } else {
      controller._notify();
    }
  }

  double get _expansion {
    final lowest = _arbiter?._sheet?.lowest;
    if (lowest == null) return 0;
    return lowest == 0 ? 1 : (1 - _position / lowest).clamp(0.0, 1.0);
  }

  void _handleMove() {
    if (!mounted) return;
    final arbiter = _arbiter;
    if (arbiter == null) return;
    widget.options.controller?._notify();
    // A persistent sheet can stay mounted while it is off-screen. The route of a
    // modal one does this itself.
    if (widget.transition == null) {
      _focusNode.descendantsAreFocusable = !arbiter.isDismissing;
    }
    // Fully open at the largest detent, and not at all at the next one.
    final next = arbiter._sheet?.stops
            .firstWhere((stop) => stop.offset > 0, orElse: () => _noStop)
            .offset ??
        0;
    widget.onMove?.call(
      arbiter.progress,
      next == 0 ? 1 : (1 - _position / next).clamp(0, 1),
    );
  }

  static const _SheetStop _noStop = (offset: 0, detent: null);

  void _animateTo(DismissibleSheetDetent detent) {
    final arbiter = _arbiter;
    if (arbiter == null) return;
    final index =
        arbiter._sheet!.stops.indexWhere((stop) => stop.detent == detent);
    assert(index >= 0, '$detent is not one of the detents of the sheet');
    _detentBeforeKeyboard = null;
    if (index >= 0) arbiter.animateToStop(index);
  }

  // Brings back a sheet that left but was not removed.
  void _comeBack() {
    _leavingFrom = null;
    _arbiter?.comeBack();
    _endBack();
  }

  void _endBack() => _back.animateBack(0, curve: Curves.easeOutCubic);

  // Flutter tells every observer about the gesture, and all that return true
  // go back. So this leaves it to a page in the sheet, if there is one.
  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent ||
        (_canContentPop && _hasPageToPop) ||
        (_arbiter?.isBusy ?? true) ||
        !(widget.onBackStart?.call() ?? false)) {
      return false;
    }
    _followBack(backEvent);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      _followBack(backEvent);

  @override
  void handleCancelBackGesture() => _endBack();

  @override
  void handleCommitBackGesture() => widget.onBackCommit?.call();

  void _followBack(PredictiveBackEvent backEvent) =>
      _back.value = _kBackGestureCurve.transform(backEvent.progress);

  // The sheet gets smaller by the same distance at any size.
  double get _backScale {
    final size = _arbiter?._layoutSize ?? Size.zero;
    final cross = widget.options.isVertical ? size.width : size.height;
    return cross == 0
        ? 1
        : 1 - min(_kBackGestureShrink / cross, 0.5) * _back.value;
  }

  void _handleDismissStart() {
    _leavingFrom = _slideFraction;
    widget.onDismissStart?.call();
    // All of the sheet has to be off-screen when it is gone.
    _letGoOfKeyboard(_arbiter!.exitDuration);
  }

  void _handleFocusChange(bool hasFocus) {
    if (hasFocus && _isKeyboardOfOther) setState(() {});
    _followKeyboard();
  }

  void _handleDragStart() {
    _detentBeforeKeyboard = null;
    // Another drag can start before the room of the last one is gone.
    _hold.stop();
    // Like a scrollable with [ScrollViewKeyboardDismissBehavior.onDrag].
    if (widget.options.dismissKeyboardOnDrag && _focusNode.hasFocus) {
      if (widget.options.side == DismissiblePageSide.down) {
        _heldRoom = _room - _heldSpace;
        _heldFrom = _keyboard + _held;
        _hold.value = 1;
      }
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  // At a small detent the focused field can be off-screen, so the sheet opens
  // fully for the keyboard. It goes back when the keyboard closes or is for a
  // field outside of it, unless the user moved it.
  void _followKeyboard() {
    final arbiter = _arbiter;
    if (!mounted || arbiter == null) return;
    if (_isKeyboardOpen && _focusNode.hasFocus) {
      if (arbiter.stop == 0 || arbiter.isBusy) return;
      _detentBeforeKeyboard ??= arbiter.detent;
      arbiter.animateToStop(0);
    } else if (_detentBeforeKeyboard != null) {
      final detent = _detentBeforeKeyboard!;
      // The app can have changed the detents meanwhile.
      final stop =
          arbiter._sheet!.stops.indexWhere((stop) => stop.detent == detent);
      if (stop >= 0 && !arbiter.isBusy) arbiter.animateToStop(stop);
      _detentBeforeKeyboard = null;
    }
  }

  // The transition moves the sheet by what is visible of it, as a fraction of
  // all of it.
  double get _slideFraction {
    final slide = widget.slide?.call() ?? 0;
    final extent = _extent;
    if (_leavingFrom != null) return _leavingFrom!;
    return extent == 0
        ? slide
        : slide * (1 - _position / extent).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _layout);

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    assert(
      constraints.hasBoundedWidth && constraints.hasBoundedHeight,
      'A sheet needs a bounded space, such as that of a Stack.',
    );
    final options = widget.options;
    final side = options.side;
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    final isLeft =
        side == (isLtr ? DismissiblePageSide.start : DismissiblePageSide.end);
    final toward = switch (side) {
      DismissiblePageSide.down => const Offset(0, 1),
      DismissiblePageSide.up => const Offset(0, -1),
      _ => Offset(isLeft ? -1 : 1, 0),
    };
    var media = MediaQuery.of(context);
    final onScreen = max(media.viewInsets.bottom, _viewKeyboard);
    if (onScreen == 0 || _focusNode.hasFocus) {
      _isKeyboardOfOther = false;
    } else if (_keyboard == 0 && _isCovered) {
      _isKeyboardOfOther = true;
    }
    _keyboard = onScreen;
    if (_isKeyboardOfOther) {
      // The keyboard also takes the safe area under it out of the padding.
      media = media.copyWith(
        viewInsets: media.viewInsets.copyWith(bottom: 0),
        padding: media.padding.copyWith(
          bottom: max(media.padding.bottom, media.viewPadding.bottom),
        ),
      );
    }
    _room = constraints.maxHeight - media.viewInsets.bottom;
    final held = _heldSpace;
    final safe = media.padding.copyWith(
      bottom: max(0, media.padding.bottom - held),
    );
    final keyboard = media.viewInsets.bottom + held;
    final margin = options.style.margin.resolve(Directionality.of(context));

    final isKeyboardOpen = _keyboard > 0;
    if (isKeyboardOpen != _isKeyboardOpen) {
      _isKeyboardOpen = isKeyboardOpen;
      WidgetsBinding.instance.addPostFrameCallback((_) => _followKeyboard());
    }

    // The margin at the edge of the screen is a part of the page, so that the
    // page moves far enough to take the sheet off-screen. The rest is around it.
    final edge = toward.dy > 0
        ? margin.bottom
        : toward.dy < 0
            ? margin.top
            : isLeft
                ? margin.left
                : margin.right;
    _edgeMargin = edge;
    final around = EdgeInsets.fromLTRB(
      margin.left - (isLeft && !options.isVertical ? edge : 0),
      margin.top - (toward.dy < 0 ? edge : 0),
      margin.right - (!isLeft && !options.isVertical ? edge : 0),
      margin.bottom - (toward.dy > 0 ? edge : 0) + keyboard,
    );

    // The sheet stays clear of what is on the opposite side, such as the status
    // bar above a bottom sheet.
    final opposite = toward.dy > 0
        ? safe.top
        : toward.dy < 0
            ? safe.bottom
            : isLeft
                ? safe.right
                : safe.left;
    // A full page only covers what the margin there does not keep clear.
    final oppositeMargin = toward.dy > 0
        ? margin.top
        : toward.dy < 0
            ? margin.bottom
            : isLeft
                ? margin.right
                : margin.left;
    final space =
        options.isVertical ? constraints.maxHeight : constraints.maxWidth;
    final detents = options.detents;
    final hasFullPage =
        detents?.any((detent) => detent is DismissibleSheetFullPageDetent) ??
            false;
    final whole = max(
      0.0,
      space - (options.isVertical ? around.vertical : around.horizontal),
    );
    final available = max(0.0, whole - opposite);
    final wholeCross = max(
      0.0,
      options.isVertical
          ? constraints.maxWidth - around.horizontal
          : constraints.maxHeight - around.vertical,
    );
    final limitedCross = options.isVertical
        ? min(options.style.maxWidth, wholeCross)
        : wholeCross;
    // One that becomes a page is laid out as wide as that. Its content is
    // narrower until then, see [_SheetStops.inset].
    final cross = hasFullPage ? wholeCross : limitedCross;

    final extents = <({double extent, DismissibleSheetDetent? detent})>[
      if (detents != null)
        for (final detent in detents)
          (
            extent: min(
              detent._resolve(space),
              max(
                0,
                (detent is DismissibleSheetFullPageDetent ? whole : available) -
                    edge,
              ),
            ),
            detent: detent,
          ),
    ]..sort((a, b) => b.extent.compareTo(a.extent));
    final double limit;
    if (extents.isNotEmpty) {
      limit = extents.first.extent + edge;
    } else {
      final wanted = space * options.style.maxExtentFactor;
      limit = min(
        available,
        edge +
            (options.isVertical ? wanted : min(wanted, options.style.maxWidth)),
      );
    }
    final smallest = extents.isEmpty ? 0.0 : limit;

    final stops = _SheetStops(
      toward: toward,
      space: whole,
      extent: smallest,
      canDismiss: options.canDismiss,
      // A page has no room above it to be pulled into.
      canStretch: options.style.enableStretch && !hasFullPage,
      // A floating sheet has a gap at the edge anyway, so it only moves. Others
      // would have to grow, with a layout for every frame.
      canOvershoot: options.style.enableStretch && !hasFullPage && edge > 0,
      inset: (cross - limitedCross) / 2,
      stops: extents.isEmpty
          ? const [_noStop]
          : [
              for (final (:extent, :detent) in extents)
                (offset: extents.first.extent - extent, detent: detent),
            ],
    );

    // What is left of the safe area once the space beside the sheet is taken off.
    double inner(double padding, double beside) => max(0, padding - beside);
    final beside = (wholeCross - cross) / 2;
    final padding = options.isVertical
        ? EdgeInsets.fromLTRB(
            inner(safe.left, margin.left + beside),
            toward.dy > 0 ? 0 : inner(safe.top, edge),
            inner(safe.right, margin.right + beside),
            toward.dy > 0 ? inner(safe.bottom, edge) : 0,
          )
        : EdgeInsets.fromLTRB(
            isLeft ? inner(safe.left, edge) : 0,
            inner(safe.top, margin.top),
            isLeft ? 0 : inner(safe.right, edge),
            inner(safe.bottom, margin.bottom),
          );

    final core = _DismissiblePageCore(
      key: _coreKey,
      sheet: stops,
      initialDetent: options.initialDetent ?? extents.lastOrNull?.detent,
      enabled: true,
      isFullScreen: true,
      contentPadding: EdgeInsets.zero,
      onDismissed: widget.onDismissed,
      onWillDismiss: widget.onWillDismiss,
      onDismissStart: _handleDismissStart,
      onExited: widget.onExited,
      onArbiterCreated: _handleArbiterCreated,
      onDragStart: _handleDragStart,
      onDragEnd: _letGoOfKeyboard,
      onDragCancel: _letGoOfKeyboard,
      direction: !options.enableDrag
          ? DismissiblePageDismissDirection.none
          : switch (side) {
              DismissiblePageSide.down => DismissiblePageDismissDirection.down,
              DismissiblePageSide.up => DismissiblePageDismissDirection.up,
              DismissiblePageSide.start =>
                DismissiblePageDismissDirection.endToStart,
              DismissiblePageSide.end =>
                DismissiblePageDismissDirection.startToEnd,
            },
      // Touches beside the sheet, such as on its margin or above a small
      // detent, are for what is behind it.
      hitTestBehavior: HitTestBehavior.deferToChild,
      // Over a button, a drag only wins once the finger has moved a little. The
      // sheet starts from there, as a list does, and does not jump to catch up.
      dragStartBehavior: DragStartBehavior.start,
      background: const DismissiblePageBackground.none(),
      borderRadius: const DismissiblePageRadius.none(),
      gesture: options.gesture,
      // The sheet sticks to the finger.
      transform: const DismissiblePageTransform(
        dragSensitivity: 1,
        minScale: 1,
        maxTransformValue: 1,
      ),
      motion: DismissiblePageMotion(
        rebound: options.motion.rebound,
        exit: options.motion.exit,
        scroll: options.motion.scroll,
        continueOnDismiss: true,
        thresholdHaptics: options.motion.thresholdHaptics,
      ),
      semanticLabel: options.semanticLabel,
      namesRoute: widget.transition != null,
      contentBuilder: (context, controller) => Padding(
        padding: EdgeInsets.only(
          left: toward.dx < 0 ? edge : 0,
          top: toward.dy < 0 ? edge : 0,
          right: toward.dx > 0 ? edge : 0,
          bottom: toward.dy > 0 ? edge : 0,
        ),
        child: _content(
          controller,
          toward,
          canGrow: edge == 0,
          keyboard: toward.dy >= 0 && margin.bottom == 0 ? keyboard : 0,
          covered: hasFullPage ? max(0, opposite - oppositeMargin) : null,
        ),
      ),
    );

    final view = Padding(
      padding: around,
      child: Align(
        alignment: Alignment(toward.dx, toward.dy),
        child: ConstrainedBox(
          constraints: options.isVertical
              ? BoxConstraints(
                  minWidth: cross,
                  maxWidth: cross,
                  minHeight: smallest,
                  maxHeight: limit,
                )
              : BoxConstraints(
                  minWidth: smallest,
                  maxWidth: limit,
                  minHeight: cross,
                  maxHeight: cross,
                ),
          child: MediaQuery(
            data: media
                .copyWith(padding: padding)
                .removeViewInsets(removeBottom: true),
            child: _SheetScope(
              inset: _isKeyboardOfOther ? 0 : _keyboard + _held,
              padsHidden: _padsHidden,
              arbiter: () => _arbiter,
              child: widget.transition == null
                  ? core
                  : AnimatedBuilder(
                      animation: Listenable.merge([widget.transition, _back]),
                      builder: (context, child) => FractionalTranslation(
                        translation: toward * _slideFraction,
                        child: Transform.scale(
                          scale: _backScale,
                          alignment: Alignment(toward.dx, toward.dy),
                          child: child,
                        ),
                      ),
                      child: core,
                    ),
            ),
          ),
        ),
      ),
    );
    // The navigator clips a modal sheet. What a persistent one moved out would
    // cover the widgets beside it.
    return widget.transition == null
        ? ClipRect(clipper: _SheetClipper(toward), child: view)
        : view;
  }

  // The back button only knows routes, so the route is told to wait.
  Widget _collapsing(Widget content) => Builder(
        builder: (context) {
          final arbiter = context
              .getInheritedWidgetOfExactType<_DismissibleScope>()!
              .arbiter;
          return ListenableBuilder(
            listenable: arbiter,
            builder: (context, child) => PopScope<Object?>(
              canPop: !widget.collapseOnBack || !arbiter.isExpanded,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop || !widget.collapseOnBack || !arbiter.isExpanded) {
                  return;
                }
                _detentBeforeKeyboard = null;
                arbiter.animateToStop(arbiter._sheet!.stops.length - 1);
              },
              child: child!,
            ),
            child: content,
          );
        },
      );

  bool get _padsHidden =>
      !widget.options.enableDrag && widget.options.detents != null;

  // Without a drag, the user can't open a sheet to see what a small detent
  // hides. That part counts as unsafe, so that a list ends above it. So does
  // what a full page covers of the status bar.
  //
  // It follows every frame of an animation on purpose, although that lays out
  // what uses the padding again: a button in a [SafeArea] moves along with the
  // edge, where a single change would make it jump.
  Widget _padUnsafe(Offset toward, double? coverable, Widget child) {
    final padsHidden = _padsHidden;
    if (!padsHidden && coverable == null) return child;
    // The hidden part is on the side it leaves to, and the covered one opposite.
    double pad(double away, double hidden, double covered) => away < 0
        ? hidden
        : away > 0
            ? covered
            : 0;
    return Builder(
      builder: (context) {
        final arbiter =
            context.getInheritedWidgetOfExactType<_DismissibleScope>()!.arbiter;
        final media = MediaQuery.of(context);
        return ListenableBuilder(
          listenable: arbiter,
          builder: (context, child) {
            final hidden = padsHidden ? arbiter.hiddenExtent : 0.0;
            final position = max(0.0, _positionOf(arbiter));
            final covered = coverable == null
                ? 0.0
                : coverable *
                    (1 - min(1, position / _pageDistance(arbiter, coverable)));
            // One that is narrower than the page it becomes is further from
            // what is unsafe on its left and right.
            final inset = coverable == null ? 0.0 : arbiter.inset;
            return MediaQuery(
              data: media.copyWith(
                padding: media.padding.copyWith(
                      left: max(0, media.padding.left - inset),
                      right: max(0, media.padding.right - inset),
                    ) +
                    EdgeInsets.fromLTRB(
                      pad(toward.dx, hidden, covered),
                      pad(toward.dy, hidden, covered),
                      pad(-toward.dx, hidden, covered),
                      pad(-toward.dy, hidden, covered),
                    ),
              ),
              child: child!,
            );
          },
          child: child,
        );
      },
    );
  }

  /// How far before a full page a sheet starts to become one, so that it loses
  /// its corners and pads what it will cover ([covered]) little by little.
  double _pageDistance(_DismissibleArbiter arbiter, double covered) => max(
        covered,
        min(
          arbiter._sheet!.nextOffset,
          _kFullPageFactor * max(covered, _kFullPageDistance),
        ),
      );

  Widget _content(
    DismissiblePageScrollController controller,
    Offset toward, {
    required bool canGrow,
    // The height of the keyboard right below the sheet.
    required double keyboard,
    // How much a full page covers of what is on the opposite side of the screen,
    // or null for a sheet that never is one.
    required double? covered,
  }) {
    final radius = widget.options.style.borderRadius ??
        switch (widget.options.side) {
          DismissiblePageSide.down =>
            const BorderRadius.vertical(top: _kSheetRadius),
          DismissiblePageSide.up =>
            const BorderRadius.vertical(bottom: _kSheetRadius),
          DismissiblePageSide.start =>
            const BorderRadiusDirectional.horizontal(end: _kSheetRadius),
          DismissiblePageSide.end =>
            const BorderRadiusDirectional.horizontal(start: _kSheetRadius),
        };
    final edgeColor = widget.options.style.edgeColor;
    // Gaps in the content belong to the sheet, not to what is behind it.
    final content = Listener(
      behavior: HitTestBehavior.opaque,
      child: Focus(
        focusNode: _focusNode,
        includeSemantics: false,
        onFocusChange: _handleFocusChange,
        child: NotificationListener<NavigationNotification>(
          onNotification: (notification) {
            _canContentPop = notification.canHandlePop;
            return false;
          },
          child: _padUnsafe(
            toward,
            covered,
            Builder(
              key: _contentKey,
              builder: (context) {
                final content = widget.options.builder(context, controller);
                // Also without [collapseOnBack], or a change of it would build
                // the content anew. A modal sheet doesn't have it.
                return widget.transition == null
                    ? _collapsing(content)
                    : content;
              },
            ),
          ),
        ),
      ),
    );

    return Builder(
      builder: (context) {
        final arbiter =
            context.getInheritedWidgetOfExactType<_DismissibleScope>()!.arbiter;
        Widget surface(BorderRadiusGeometry corners, Widget child) =>
            _SheetStretch(
              arbiter: arbiter,
              // A floating sheet has a gap at the edge anyway.
              toward: canGrow ? toward : null,
              child: CustomPaint(
                painter: edgeColor == null
                    ? null
                    : _EdgePainter(
                        arbiter: arbiter,
                        toward: canGrow ? toward : null,
                        color: edgeColor,
                        keyboard: keyboard,
                      ),
                child: ClipRRect(
                  borderRadius: corners,
                  // Without corners a clip would only cut off the content's
                  // shadow.
                  clipBehavior:
                      corners.resolve(TextDirection.ltr) == BorderRadius.zero
                          ? Clip.none
                          : Clip.antiAlias,
                  child: child,
                ),
              ),
            );
        if (covered == null) return surface(radius, content);
        return ListenableBuilder(
          listenable: arbiter,
          builder: (context, child) {
            final position = max(0.0, _positionOf(arbiter));
            // Without a smaller detent it is always a page, and only gets its
            // corners back while it is dragged away.
            final near = _pageDistance(arbiter, covered);
            return surface(
              BorderRadiusGeometry.lerp(
                BorderRadius.zero,
                radius,
                min(1, position / near),
              )!,
              child!,
            );
          },
          child: content,
        );
      },
    );
  }
}

/// What the content of a sheet can know about it.
class _SheetScope extends InheritedWidget {
  const _SheetScope({
    required this.inset,
    required this.padsHidden,
    required this.arbiter,
    required super.child,
  });

  /// How much of the keyboard is below the sheet, also if a Scaffold around it
  /// made the room.
  final double inset;

  /// Whether the part that a detent hides is in [MediaQueryData.padding].
  final bool padsHidden;

  /// What moves the sheet. It is only there once the sheet is laid out.
  final _DismissibleArbiter? Function() arbiter;

  @override
  bool updateShouldNotify(_SheetScope oldWidget) =>
      inset != oldWidget.inset || padsHidden != oldWidget.padsHidden;
}

/// Continues the sheet at its edge of the screen: behind the keyboard, and in
/// the gap that its content can leave while it is stretched.
///
/// It doesn't listen to [arbiter], or every move would paint the content again.
/// A stretch lays the sheet out again, which paints this too.
class _EdgePainter extends CustomPainter {
  _EdgePainter({
    required this.arbiter,
    required this.toward,
    required this.color,
    required this.keyboard,
  });

  final _DismissibleArbiter arbiter;

  /// Where the sheet is stretched from, or null if it is not at the edge.
  final Offset? toward;
  final Color color;

  /// The height of the keyboard right below the sheet.
  final double keyboard;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    // Both start a little earlier, so that no line shows before them.
    if (keyboard > 0) {
      canvas.drawRect(
        Rect.fromLTRB(0, size.height - 1, size.width, size.height + keyboard),
        paint,
      );
    }
    final toward = this.toward;
    if (toward == null) return;
    final gap = -(arbiter._sheet?.along(arbiter.offset) ?? 0);
    if (gap <= 0) return;
    final Size(:width, :height) = size;
    canvas.drawRect(
      Rect.fromLTRB(
        toward.dx > 0 ? width - gap - 1 : 0,
        toward.dy > 0 ? height - gap - 1 : 0,
        toward.dx < 0 ? gap + 1 : width,
        toward.dy < 0 ? gap + 1 : height,
      ),
      paint,
    );
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_EdgePainter oldDelegate) =>
      arbiter != oldDelegate.arbiter ||
      toward != oldDelegate.toward ||
      color != oldDelegate.color ||
      keyboard != oldDelegate.keyboard;
}

/// Clips a sheet at its edge of the space only, so that a shadow on its other
/// sides stays.
class _SheetClipper extends CustomClipper<Rect> {
  const _SheetClipper(this.toward);

  final Offset toward;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
        toward.dx < 0 ? 0 : Rect.largest.left,
        toward.dy < 0 ? 0 : Rect.largest.top,
        toward.dx > 0 ? size.width : Rect.largest.right,
        toward.dy > 0 ? size.height : Rect.largest.bottom,
      );

  @override
  bool shouldReclip(_SheetClipper oldClipper) => toward != oldClipper.toward;
}

/// Makes a sheet that is pulled past fully open larger, by the gap that would
/// open between it and the edge of the screen. The sheet grows out of its own
/// bounds, so nothing around it is laid out again.
class _SheetStretch extends SingleChildRenderObjectWidget {
  const _SheetStretch({
    required this.arbiter,
    required this.toward,
    super.child,
  });

  final _DismissibleArbiter arbiter;
  final Offset? toward;

  @override
  _RenderSheetStretch createRenderObject(BuildContext context) =>
      _RenderSheetStretch(arbiter, toward);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSheetStretch renderObject,
  ) {
    renderObject
      ..arbiter = arbiter
      ..toward = toward;
  }
}

class _RenderSheetStretch extends RenderShiftedBox {
  _RenderSheetStretch(this._arbiter, this._toward) : super(null);

  _DismissibleArbiter _arbiter;
  set arbiter(_DismissibleArbiter value) {
    if (value == _arbiter) return;
    if (attached) {
      _arbiter.removeListener(_handleMove);
      value.addListener(_handleMove);
    }
    _arbiter = value;
    _handleMove();
  }

  Offset? _toward;
  set toward(Offset? value) {
    if (value == _toward) return;
    _toward = value;
    _handleMove();
  }

  double _gap = 0;

  // The size without a stretch, and what it was measured with. It is kept during
  // a stretch, or the child would be laid out twice in every frame.
  Size? _baseSize;
  BoxConstraints? _baseConstraints;

  double get _currentGap {
    final toward = _toward;
    if (toward == null) return 0;
    final offset = _arbiter.offset;
    return max(0, -(offset.dx * toward.dx + offset.dy * toward.dy));
  }

  void _handleMove() {
    if (_currentGap != _gap) markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _arbiter.addListener(_handleMove);
  }

  @override
  void detach() {
    _arbiter.removeListener(_handleMove);
    super.detach();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      child?.getDryLayout(constraints) ?? constraints.smallest;

  @override
  void performLayout() {
    _gap = _currentGap;
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    // With detents the size is known, and the child is only laid out once.
    final isTight = constraints.isTight;
    if (isTight) {
      _baseSize = constraints.smallest;
    } else if (_gap == 0 ||
        _baseSize == null ||
        _baseConstraints != constraints) {
      child.layout(constraints, parentUsesSize: true);
      _baseSize = child.size;
    }
    _baseConstraints = constraints;
    size = _baseSize!;
    final parentData = child.parentData! as BoxParentData;
    parentData.offset = Offset.zero;
    final toward = _toward;
    if (_gap == 0 || toward == null) {
      if (isTight) child.layout(constraints, parentUsesSize: true);
      return;
    }
    child.layout(
      BoxConstraints.tight(
        Size(
          size.width + _gap * toward.dx.abs(),
          size.height + _gap * toward.dy.abs(),
        ),
      ),
      parentUsesSize: true,
    );
    // It grows towards the edge of the screen.
    parentData.offset = Offset(
      toward.dx < 0 ? -_gap : 0,
      toward.dy < 0 ? -_gap : 0,
    );
  }
}
