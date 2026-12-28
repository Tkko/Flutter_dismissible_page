part of '../dismissible_page.dart';

/// Lets descendants reach the page's arbiter for [DismissiblePage.dismiss].
class _DismissibleScope extends InheritedWidget {
  const _DismissibleScope({required this.arbiter, required super.child});

  final _DismissibleArbiter arbiter;

  @override
  bool updateShouldNotify(_DismissibleScope oldWidget) =>
      arbiter != oldWidget.arbiter;
}

class _DismissiblePageCore extends StatefulWidget {
  const _DismissiblePageCore({
    required this.contentBuilder,
    required this.enabled,
    required this.onDismissed,
    required this.isFullScreen,
    required this.background,
    required this.borderRadius,
    required this.direction,
    required this.gesture,
    required this.transform,
    required this.dragStartBehavior,
    required this.motion,
    required this.hitTestBehavior,
    required this.contentPadding,
    this.controller,
    this.semanticLabel,
    this.onDragStart,
    this.onDragEnd,
    this.onDragCancel,
    this.onDragUpdate,
    this.onDragEvent,
    this.onWillDismiss,
    this.onDismissStart,
    this.sheet,
    this.initialDetent,
    this.onExited,
    this.onArbiterCreated,
    this.namesRoute = false,
    super.key,
  });

  final Widget Function(
    BuildContext context,
    DismissiblePageScrollController controller,
  ) contentBuilder;
  final DismissiblePageScrollController? controller;
  final VoidCallback onDismissed;
  final bool enabled;
  final bool isFullScreen;
  final DismissiblePageBackground background;
  final DismissiblePageRadius borderRadius;
  final DismissiblePageDismissDirection direction;
  final DismissiblePageGesture gesture;
  final DismissiblePageTransform transform;
  final String? semanticLabel;
  final DragStartBehavior dragStartBehavior;
  final VoidCallback? onDragStart;
  final VoidCallback? onDragEnd;
  final VoidCallback? onDragCancel;
  final ValueChanged<DismissiblePageDragUpdateDetails>? onDragUpdate;
  final ValueChanged<DismissiblePageEvent>? onDragEvent;
  final FutureOr<bool> Function()? onWillDismiss;
  final VoidCallback? onDismissStart;
  final DismissiblePageMotion motion;
  final HitTestBehavior hitTestBehavior;
  final EdgeInsetsGeometry contentPadding;

  /// Where a sheet rests, or null for a page.
  final _SheetStops? sheet;
  final DismissibleSheetDetent? initialDetent;

  /// Called when the page has left the screen.
  final VoidCallback? onExited;

  /// Called when the page is first built.
  final ValueChanged<_DismissibleArbiter>? onArbiterCreated;

  /// Whether [semanticLabel] is what screen readers announce when the route
  /// opens.
  final bool namesRoute;

  @override
  State<_DismissiblePageCore> createState() => _DismissiblePageCoreState();
}

/// A touch, or trackpad gesture, that is down on the page.
class _PagePointer {
  _PagePointer(this.down) : last = down;

  /// Where it went down, in global coordinates.
  final Offset down;

  /// Where it is now.
  Offset last;
}

/// How the current scroll of one scrollable began.
class _ScrollGesture {
  const _ScrollGesture({
    this.beganAtStart = false,
    this.beganAtEnd = false,
    this.beganInBounce = false,
    this.inRegion = true,
    this.pointer,
  });

  /// Where the scrollable was when the finger went down. A pull only dismisses
  /// the page when the gesture began at that edge: scrolling quickly to the top
  /// and carrying on must not turn into a dismissal.
  final bool beganAtStart;
  final bool beganAtEnd;

  /// Whether the finger grabbed the scrollable while it was bouncing.
  /// Quick flicks to the edge can land there, so such a drag dismisses by
  /// distance, not by speed.
  final bool beganInBounce;

  /// Whether the finger went down inside the drag region, and not on a
  /// scrollbar.
  final bool inRegion;

  /// The pointer that scrolls, or null when it is not known.
  final int? pointer;

  bool isArmed(ScrollMetrics metrics) =>
      metrics.pixels < (metrics.minScrollExtent + metrics.maxScrollExtent) / 2
          ? beganAtStart
          : beganAtEnd;
}

class _DismissiblePageCoreState extends State<_DismissiblePageCore>
    with TickerProviderStateMixin {
  late _DismissibleArbiter _arbiter;
  DismissiblePageScrollController? _internalController;

  // Keeps the content subtree (and its scroll state) alive when [enabled]
  // flips and the wrapper structure around it changes.
  final GlobalKey _contentKey = GlobalKey();

  DismissiblePageScrollController get _effectiveController =>
      widget.controller ??
      (_internalController ??= DismissiblePageScrollController());

  @override
  void initState() {
    super.initState();
    _initArbiter();
    _arbiter
      ..updateSheet(widget.sheet, initial: widget.initialDetent)
      ..onExited = widget.onExited
      ..dragRegionTest = _beganInDragRegion
      ..pointerLocator = _pointerAt
      ..isPointerDown = _pointers.containsKey
      ..pointersDown = (() => _pointers.keys)
      ..isRouteLeaving = _isRouteLeaving;
    widget.onArbiterCreated?.call(_arbiter);
    _attachController();
  }

  // Whether the route of this page was popped or removed, or one around it when
  // navigators are nested. Such a page stays for the exit transition, and
  // dismissing it then would pop the route below.
  bool _isRouteLeaving() {
    BuildContext? context = this.context;
    while (context != null && context.mounted) {
      final route = ModalRoute.of(context);
      if (route == null) return false;
      if (!route.isActive) return true;
      context = route.navigator?.context;
    }
    return false;
  }

  void _attachController() {
    if (widget.enabled) {
      _effectiveController._arbiter = _arbiter;
    } else {
      _detachController(_effectiveController);
    }
  }

  // A controller can already belong to the page that replaces this one, which
  // attaches before this page is disposed.
  void _detachController(DismissiblePageScrollController? controller) {
    if (controller?._arbiter == _arbiter) controller?._arbiter = null;
  }

  @override
  void didUpdateWidget(_DismissiblePageCore oldWidget) {
    super.didUpdateWidget(oldWidget);
    _arbiter.updateCallbacks(
      onDismissed: widget.onDismissed,
      onDragStart: widget.onDragStart,
      onDragEnd: widget.onDragEnd,
      onDragCancel: widget.onDragCancel,
      onDragUpdate: widget.onDragUpdate,
      onDragEvent: widget.onDragEvent,
      onWillDismiss: widget.onWillDismiss,
      onDismissStart: widget.onDismissStart,
    );
    if (widget.controller != oldWidget.controller) {
      _detachController(oldWidget.controller ?? _internalController);
    }
    _arbiter.updateConfig(
      direction: widget.direction,
      gesture: widget.gesture,
      background: widget.background,
      borderRadius: widget.borderRadius,
      transform: widget.transform,
      motion: widget.motion,
    );
    final offset = _arbiter.offset;
    _arbiter
      ..updateSheet(widget.sheet)
      ..onExited = widget.onExited;
    // The finger did not make this move, so it is not a part of its speed.
    if (_arbiter.offset != offset) _trackedSource = null;
    if (oldWidget.enabled && !widget.enabled) {
      // Callbacks must not run mid-build, so settle the page after this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.enabled) _arbiter.reset();
      });
    }
    _attachController();
    if (widget.controller != oldWidget.controller) {
      // A list that is dragging the page moves to the new controller in this
      // frame. One that does not can no longer report the end of its drag.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final driver = _arbiter.driver;
        if (mounted &&
            driver is _DismissiblePageScrollPosition &&
            driver._arbiter != _arbiter) {
          _arbiter.cancelDrag();
        }
      });
    }
  }

  void _initArbiter() {
    _arbiter = _DismissibleArbiter(
      direction: widget.direction,
      gesture: widget.gesture,
      background: widget.background,
      borderRadius: widget.borderRadius,
      transform: widget.transform,
      motion: widget.motion,
      onDismissed: widget.onDismissed,
      onDragStart: widget.onDragStart,
      onDragEnd: widget.onDragEnd,
      onDragCancel: widget.onDragCancel,
      onDragUpdate: widget.onDragUpdate,
      onDragEvent: widget.onDragEvent,
      onWillDismiss: widget.onWillDismiss,
      onDismissStart: widget.onDismissStart,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _detachController(widget.controller ?? _internalController);
    _internalController?.dispose();
    _arbiter.dispose();
    super.dispose();
  }

  // Whether a touch at [globalPosition] falls inside the drag region of the
  // page. The region is measured on the page itself, as the user sees it: a
  // page that is displaced or scaled by a drag or a rebound is mapped back to
  // its resting frame first.
  bool _isInDragRegion(Offset globalPosition) {
    final region = widget.gesture.dragRegion;
    if (region.isAnywhere) return true;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return true;
    final size = box.size;
    final center = size.center(Offset.zero);
    final scale = max(_arbiter.scale, 0.01);
    final onPage = center +
        (box.globalToLocal(globalPosition) - center - _arbiter.offset) / scale;
    // A sheet can be narrower than its box.
    final inset = _arbiter.inset;
    return region.contains(
      onPage - Offset(inset, 0),
      Size(size.width - 2 * inset, size.height),
      Directionality.of(context),
    );
  }

  // The pointers that are down on the page.
  final Map<int, _PagePointer> _pointers = {};

  void _addPointer(PointerEvent event) {
    if (mounted && _pointers.isEmpty) _settleOpenDrag();
    _pointers[event.pointer] = _PagePointer(event.position);
    if (mounted) _arbiter.handlePointerDown(event.pointer);
  }

  // With no finger down, a drag can still be open for two reasons. The finger
  // left a bouncing list, which reports that with the first frame of its spring:
  // the drag ends as it would then. Or its list was removed, and nothing will
  // report the end: the page goes back.
  void _settleOpenDrag() {
    final driver = _arbiter.driver;
    if (driver is BuildContext && driver.mounted) {
      _endScrollDrag();
    } else {
      _arbiter.cancelDrag();
    }
  }

  void _handlePointerDown(PointerDownEvent event) => _addPointer(event);

  void _handlePointerMove(PointerMoveEvent event) {
    _pointers[event.pointer]?.last = event.position;
  }

  void _handlePointerUp(PointerUpEvent event) => _removePointer(event);

  void _removePointer(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (!mounted || _pointers.containsKey(_arbiter.driverPointer)) return;
    // A list that was removed during the drag does not report its end.
    final driver = _arbiter.driver;
    if (driver is BuildContext && !driver.mounted && !_arbiter.handOver()) {
      _arbiter.cancelDrag();
    }
  }

  // The system took the pointer away, or a route was pushed or popped, which
  // makes the Navigator cancel the pointers. Recognizers report that as the end
  // of a drag, like a release, which would dismiss a page past its threshold.
  // This runs before them, so they find no drag to end.
  //
  // Another finger that is still down may hold the page, or take it over, and
  // then the page stays.
  void _handlePointerCancel(PointerCancelEvent event) {
    _pointers.remove(event.pointer);
    if (!mounted || _pointers.containsKey(_arbiter.driverPointer)) return;
    if (_isHeldWithout(event.pointer)) return;
    if (!_arbiter.handOver()) _arbiter.cancelDrag();
  }

  // Whether the drag goes on without [cancelled]. A recognizer that several
  // fingers move continues with the others when the first one lifts.
  bool _isHeldWithout(int cancelled) => _arbiter.driver == this
      ? _panPointers.any(
          (pointer) => pointer != cancelled && _pointers.containsKey(pointer),
        )
      : cancelled != _arbiter.driverPointer && _pointers.isNotEmpty;

  // The pointers that the page's own pan follows.
  final Set<int> _panPointers = {};

  void _handlePanZoomStart(PointerPanZoomStartEvent event) =>
      _addPointer(event);

  void _handlePanZoomUpdate(PointerPanZoomUpdateEvent event) {
    _pointers[event.pointer]?.last = event.position + event.pan;
  }

  void _handlePanZoomEnd(PointerPanZoomEndEvent event) => _removePointer(event);

  // A wheel over a sheet, where no list takes it: there is none, or it is too
  // short to scroll.
  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    // Also for a list, which acts on the wheel after this.
    _arbiter.isWheelInRegion = _arbiter.isInDragRegion(event.position);
    if (!_arbiter.takesWheel(event.scrollDelta)) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _arbiter.handleWheel();
      event.respond(allowPlatformDefault: false);
    });
  }

  // The pointer of a drag that a scrollable reports at [globalPosition]. Drag
  // details do not name their pointer, so it is the one closest to there.
  int? _pointerAt(Offset globalPosition) {
    int? closest;
    var closestDistance = double.infinity;
    for (final MapEntry(key: id, value: pointer) in _pointers.entries) {
      final distance = min(
        (pointer.last - globalPosition).distance,
        (pointer.down - globalPosition).distance,
      );
      if (distance < closestDistance) {
        closest = id;
        closestDistance = distance;
      }
    }
    return closest;
  }

  // Whether a drag that a scrollable reports at [globalPosition] began inside
  // the drag region. Scrollables report where they recognized the drag, which
  // is past the touch slop, so the region is tested where the finger went down.
  bool _beganInDragRegion(Offset globalPosition) => _isInDragRegion(
        _pointers[_pointerAt(globalPosition)]?.down ?? globalPosition,
      );

  // Whether the page could follow a drag along its axis. One that is displaced,
  // for example by a rebound, can be grabbed and moved back as well.
  bool _canFollow(Offset movement) =>
      _arbiter.isOffsetNonZero ||
      _arbiter.isDeltaAllowed(movement) ||
      _arbiter.canStretch(movement);

  // The pan of the page itself. A pointer that goes down outside the drag
  // region is not allowed, so it never enters the gesture arena and every
  // finger is judged on its own.
  GestureRecognizerFactory _panFactory(BuildContext context) {
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    return GestureRecognizerFactoryWithHandlers<_RegionPanGestureRecognizer>(
      () => _RegionPanGestureRecognizer(
        isInRegion: _isInDragRegion,
        canFollow: _canFollow,
        pointers: _panPointers,
      ),
      (recognizer) {
        recognizer
          ..direction = widget.direction
          ..dragStartBehavior = widget.dragStartBehavior
          ..gestureSettings = gestureSettings
          // No onCancel: it reports a pointer that this pan never won, such as
          // a second finger on a list, while a list may be dragging the page.
          ..onUpdate = _handlePanUpdate
          ..onEnd = _handlePanEnd;
      },
    );
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (!_arbiter.claim(this, _pointerAt(details.globalPosition))) return;
    _arbiter.applyDelta(details.delta);
  }

  // Pointer velocities are finger speeds, while the page moves at
  // [dragSensitivity] times the finger; the arbiter works in page pixels.
  Offset _pageVelocity(Velocity velocity) =>
      velocity.pixelsPerSecond * widget.transform.dragSensitivity;

  // The pan also wins a finger that only rests on the page while a list drags
  // it. Lifting that finger does not let go of the page.
  void _handlePanEnd(DragEndDetails details) {
    _arbiter.release(this);
    if (_arbiter.driver != this) return;
    _arbiter.endDrag(velocity: _pageVelocity(details.velocity));
  }

  // Bouncing scrollables hand over to a spring when the finger lifts, and no
  // notification carries the release velocity, so it is estimated from the
  // deltas applied to the page.
  VelocityTracker _releaseTracker = VelocityTracker.withKind(
    PointerDeviceKind.touch,
  );

  // The scrollable whose deltas [_releaseTracker] holds.
  Object? _trackedSource;

  void _endScrollDrag() {
    final driver = _arbiter.driver;
    final gesture = driver == null ? null : _scrollGestures[driver];
    _arbiter.endDrag(
      canFling: !(gesture?.beganInBounce ?? false),
      velocity: _trackedSource == _arbiter.driver
          ? _releaseTracker.getVelocity().pixelsPerSecond
          : Offset.zero,
    );
  }

  void _applyScrollDelta(
    Object source,
    int? pointer,
    Offset delta,
    Duration? timeStamp,
  ) {
    if (!_arbiter.claim(source, pointer)) return;
    if (!_arbiter.isDragging || _trackedSource != source) {
      _releaseTracker = VelocityTracker.withKind(PointerDeviceKind.touch);
      _trackedSource = source;
    }
    _arbiter.applyDelta(delta);
    if (timeStamp != null) {
      _releaseTracker.addPosition(timeStamp, _arbiter.offset);
    }
  }

  // A reverse scroll that reaches the origin stops the page there, and the rest
  // of the gesture belongs to the list. Carrying on through the origin would
  // drag the page away on the other side, and dismiss it. Taking the drag first
  // stops a running rebound, and a page held by a pending confirmation stays.
  void _settleAtOrigin(bool isVertical) {
    _arbiter.startDrag();
    if (!_arbiter.isDragging) return;
    final offset = _arbiter.offset;
    _arbiter
      ..setOffset(isVertical ? Offset(offset.dx, 0) : Offset(0, offset.dy))
      ..endDrag(canDismiss: false);
  }

  // Whether a page inside this one, around the scrollable at [context], has the
  // scroll: it follows the finger, waits for a confirmation or leaves. It got
  // the notification first. A sheet has every scroll in it.
  bool _isTakenByInnerPage(BuildContext? context) {
    InheritedElement? scopeOf(BuildContext? context) =>
        context?.getElementForInheritedWidgetOfExactType<_DismissibleScope>();

    var element = scopeOf(context);
    while (element != null) {
      final arbiter = (element.widget as _DismissibleScope).arbiter;
      if (arbiter == _arbiter) return false;
      if (arbiter.isBusy || arbiter._sheet != null) return true;
      Element? parent;
      element.visitAncestorElements((ancestor) {
        parent = ancestor;
        return false;
      });
      element = scopeOf(parent);
    }
    return false;
  }

  // How the current scroll of each scrollable began, by its context. Several can
  // scroll at once, such as a list under a finger and a carousel that advances
  // by itself.
  final Expando<_ScrollGesture> _scrollGestures = Expando();

  bool _onScrollNotification(ScrollNotification notification) {
    // Only a list with its controller moves a sheet. Another one has already
    // scrolled when it reports that, so both would move at once.
    if (notification.depth != 0 || widget.sheet != null) {
      return false;
    }

    // A position of this page's controller moves the page itself, in
    // applyUserOffset. Handling its notifications too would apply every delta
    // twice. The notification's metrics are a copy, so the position is matched
    // by context. A DismissiblePageScrollController that was not given to this
    // page has no arbiter and still relies on the notifications below.
    final scrollContext = notification.context;
    if (_effectiveController.positions.any(
      (position) => position.context.notificationContext == scrollContext,
    )) {
      return false;
    }

    // Notifications made by hand may have no context; those count as one source.
    final source = scrollContext ?? _scrollGestures;

    if (notification is ScrollStartNotification) {
      final metrics = notification.metrics;
      final position = notification.dragDetails?.globalPosition;
      _scrollGestures[source] = _ScrollGesture(
        beganAtStart:
            metrics.pixels <= metrics.minScrollExtent + _kEdgeTolerance,
        beganAtEnd: metrics.pixels >= metrics.maxScrollExtent - _kEdgeTolerance,
        beganInBounce: _isBouncing(metrics),
        inRegion: position == null ||
            !_isScrollbarDrag(notification.dragDetails) &&
                _beganInDragRegion(position),
        pointer: position == null ? null : _pointerAt(position),
      );
      return false;
    }

    final gesture = _scrollGestures[source] ?? const _ScrollGesture();

    if (notification is OverscrollNotification) {
      // A velocity means that a fling hit the edge, with no finger pulling.
      if (!gesture.inRegion || notification.velocity != 0) return false;
      // Overscroll at the start edge reports a negative amount.
      final armed = notification.overscroll < 0
          ? gesture.beganAtStart
          : gesture.beganAtEnd;
      if (!armed || _isTakenByInnerPage(scrollContext)) return false;
      final physicalDelta = _physicalScrollDelta(
        -notification.overscroll,
        notification.metrics.axisDirection,
      );
      final delta = notification.metrics.axis == Axis.vertical
          ? Offset(0, physicalDelta)
          : Offset(physicalDelta, 0);
      if (_arbiter.isDeltaAllowed(delta)) {
        _applyScrollDelta(
          source,
          gesture.pointer,
          delta,
          notification.dragDetails?.sourceTimeStamp,
        );
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final dragDetails = notification.dragDetails;
      if (dragDetails == null) {
        // Movement without a finger is the list's own spring or fling: the
        // finger has lifted. Settle the page now rather than letting the
        // spring drag it back to the origin.
        _arbiter.release(source);
        if (_arbiter.isDragging && _arbiter.driver == source) {
          if (_pointers.containsKey(gesture.pointer)) {
            // The finger is still down, so code scrolls the list, which no
            // longer follows the finger.
            _arbiter.cancelDrag();
            return false;
          }
          _endScrollDrag();
        }
        return false;
      }

      if (!gesture.inRegion ||
          widget.direction == DismissiblePageDismissDirection.none ||
          _isTakenByInnerPage(scrollContext)) {
        return false;
      }

      final isVertical = notification.metrics.axis == Axis.vertical;
      final currentCoord = isVertical ? _arbiter.offset.dy : _arbiter.offset.dx;
      if (_arbiter.isHeldByOther(source)) {
        // The list scrolls on its own, and takes the page over when the finger
        // that holds it lifts.
        if (currentCoord != 0) _arbiter.claim(source, gesture.pointer);
        return false;
      }

      // If page is currently offset, consume reverse scroll back towards origin
      if (currentCoord != 0) {
        // The list resists a drag that grabbed its bounce, and such a drag only
        // dismisses by distance, so the page follows the finger instead.
        final physicalDelta = gesture.beganInBounce
            ? (isVertical ? dragDetails.delta.dy : dragDetails.delta.dx)
            : _physicalScrollDelta(
                -(notification.scrollDelta ?? 0),
                notification.metrics.axisDirection,
              );
        if (currentCoord * physicalDelta > 0 &&
            _arbiter.isOnForbiddenSide(notification.metrics.axis)) {
          // Past its origin, where it cannot be dragged to: it goes home while
          // the list scrolls.
          if (_arbiter.driver == source) _arbiter.endDrag(canDismiss: false);
          return false;
        }
        final nextCoord =
            currentCoord + physicalDelta * _arbiter.dragSensitivity;
        if (currentCoord * nextCoord <= 0) {
          _settleAtOrigin(isVertical);
          return false;
        }
        final delta =
            isVertical ? Offset(0, physicalDelta) : Offset(physicalDelta, 0);
        _applyScrollDelta(
          source,
          gesture.pointer,
          delta,
          dragDetails.sourceTimeStamp,
        );
        return false;
      }

      // Only a drag further out of range pulls the page. Pushing back into
      // range is the list recovering from its overscroll.
      final metrics = notification.metrics;
      final scrollDelta = notification.scrollDelta ?? 0;
      final isLeavingRange = metrics.pixels < metrics.minScrollExtent
          ? scrollDelta < 0
          : metrics.pixels > metrics.maxScrollExtent && scrollDelta > 0;
      if (isLeavingRange && gesture.isArmed(metrics)) {
        if (_arbiter.isDeltaAllowed(dragDetails.delta)) {
          _applyScrollDelta(
            source,
            gesture.pointer,
            dragDetails.delta,
            dragDetails.sourceTimeStamp,
          );
        }
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      _arbiter.release(source);
      if (_arbiter.isDragging && _arbiter.driver == source) {
        // Fling velocity comes from the drag that ended the scroll, if any.
        final endVelocity = notification.dragDetails?.velocity;
        if (endVelocity == null && _pointers.containsKey(gesture.pointer)) {
          // Stopped by code, such as jumpTo, while the finger is still down.
          _arbiter.cancelDrag();
          return false;
        }
        _arbiter.endDrag(
          canFling: !gesture.beganInBounce,
          velocity:
              endVelocity == null ? Offset.zero : _pageVelocity(endVelocity),
        );
      }
      return false;
    }

    return false;
  }

  // Kept, or every build would tell all lists about a change.
  _FlingScrollPhysics? _scrollPhysics;

  ScrollBehavior _scrollBehavior(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    final motion = switch (widget.motion.scroll) {
      DismissiblePagePlatformScroll() => null,
      final DismissiblePageFlingScroll fling => fling,
      DismissiblePageAdaptiveScroll() => switch (
            behavior.getPlatform(context)) {
          TargetPlatform.iOS || TargetPlatform.macOS => null,
          _ => const DismissiblePageFlingScroll(),
        },
    };
    if (motion == null) return behavior;
    final platform = behavior.getScrollPhysics(context);
    if (_scrollPhysics?.motion != motion ||
        _scrollPhysics?.parent.runtimeType != platform.runtimeType) {
      _scrollPhysics = _FlingScrollPhysics(motion, parent: platform);
    }
    return behavior.copyWith(physics: _scrollPhysics);
  }

  @override
  Widget build(BuildContext context) {
    return _DismissibleScope(arbiter: _arbiter, child: _buildContent(context));
  }

  final GlobalKey _transformKey = GlobalKey();

  // A leaving sheet that gets another size is moved during layout, after it was
  // built. Waiting for the next build would show it at the wrong place first.
  void _placeLeavingSheet() {
    if (widget.sheet == null || !_arbiter.isDismissing) return;
    final transform = _transformKey.currentContext?.findRenderObject();
    if (transform is! RenderTransform) return;
    final offset = _arbiter.offset;
    transform.transform = Matrix4.translationValues(offset.dx, offset.dy, 0);
  }

  Widget _buildContent(BuildContext context) {
    final effectiveController = _effectiveController;
    final contentWithController = RepaintBoundary(
      key: _contentKey,
      child: PrimaryScrollController(
        controller: effectiveController,
        automaticallyInheritForPlatforms:
            widget.sheet == null ? _kMobilePlatforms : _kAllPlatforms,
        child: ScrollConfiguration(
          behavior: _scrollBehavior(context),
          child: widget.contentBuilder(context, effectiveController),
        ),
      ),
    );

    if (!widget.enabled) {
      final initialColor = widget.background.resolveColor(0);
      final initialRadius = widget.borderRadius.resolveRadius(0);
      Widget content = contentWithController;
      if (initialRadius > 0) {
        content = ClipRRect(
          borderRadius: BorderRadius.circular(initialRadius),
          child: content,
        );
      }
      final body = widget.contentPadding == EdgeInsets.zero
          ? content
          : Padding(
              padding: widget.contentPadding,
              child: content,
            );
      return initialColor == null
          ? body
          : ColoredBox(color: initialColor, child: body);
    }

    final hasRadius = !widget.borderRadius.isNone;
    final hasBackground = !widget.background.isNone;

    return LayoutBuilder(
      builder: (context, constraints) {
        _arbiter.updateTextDirection(Directionality.of(context));
        // Far enough to be off-screen, also for a page smaller than its space.
        final screen =
            constraints.hasBoundedWidth && constraints.hasBoundedHeight
                ? Size.zero
                : MediaQuery.maybeSizeOf(context) ?? Size.zero;
        final space = Size(
          constraints.hasBoundedWidth ? constraints.maxWidth : screen.width,
          constraints.hasBoundedHeight ? constraints.maxHeight : screen.height,
        );
        void updateSize(Size size) {
          _arbiter.updateLayout(
            size,
            Size(
              max(size.width, space.width),
              max(size.height, space.height),
            ),
          );
          _placeLeavingSheet();
        }

        // Known before the page is built, when it has no choice.
        if (constraints.isTight) updateSize(constraints.biggest);

        final page = NotificationListener<ScrollNotification>(
          onNotification: _onScrollNotification,
          child: Listener(
            onPointerDown: _handlePointerDown,
            onPointerMove: _handlePointerMove,
            onPointerUp: _handlePointerUp,
            onPointerCancel: _handlePointerCancel,
            onPointerPanZoomStart: _handlePanZoomStart,
            onPointerPanZoomUpdate: _handlePanZoomUpdate,
            onPointerPanZoomEnd: _handlePanZoomEnd,
            onPointerSignal: widget.sheet == null ? null : _handlePointerSignal,
            child: RawGestureDetector(
              behavior: widget.hitTestBehavior,
              gestures: <Type, GestureRecognizerFactory>{
                _RegionPanGestureRecognizer: _panFactory(context),
              },
              child: RepaintBoundary(
                child: ListenableBuilder(
                  listenable: _arbiter,
                  builder: (context, child) {
                    final details = _arbiter.currentDetails;

                    var content = child!;
                    if (widget.sheet != null) {
                      // Around its semantics node, which would otherwise cover
                      // what is beside a narrower sheet.
                      content = Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: _arbiter.inset),
                        child: content,
                      );
                    }
                    if (hasRadius) {
                      content = ClipRRect(
                        borderRadius: BorderRadius.circular(details.radius),
                        clipBehavior:
                            details.radius > 0 ? Clip.antiAlias : Clip.none,
                        child: content,
                      );
                    }

                    Widget body = Transform(
                      key: _transformKey,
                      alignment: Alignment.center,
                      transform: Matrix4.diagonal3Values(
                        details.scale,
                        details.scale,
                        1,
                      )..setTranslationRaw(
                          details.offset.dx,
                          details.offset.dy,
                          0,
                        ),
                      child: content,
                    );

                    if (widget.contentPadding != EdgeInsets.zero) {
                      body = Padding(
                        padding: widget.contentPadding,
                        child: body,
                      );
                    }

                    if (hasBackground) {
                      // Stays in the tree without a color as well. Taking it
                      // out would remount the content, and a list in it would
                      // lose the drag that pulls the page.
                      body = _PageBackground(
                        color:
                            widget.background.resolveColor(details.progress) ??
                                _kTransparent,
                        child: body,
                      );
                    }

                    return body;
                  },
                  // A sheet can rest partly off-screen, so its node has to move
                  // with it. Otherwise it would cover what is beside it.
                  child: widget.sheet == null
                      ? contentWithController
                      : _annotate(contentWithController),
                ),
              ),
            ),
          ),
        );

        final sized = _PageSize(onLayout: updateSize, child: page);
        return widget.sheet == null ? _annotate(sized) : sized;
      },
    );
  }

  // Assistive technologies get the swipe-to-dismiss action, and the page a
  // label when it is given one. The content keeps its own nodes, or a lone
  // button would merge into the page and become as large as it.
  Widget _annotate(Widget child) {
    final canDrag = widget.direction != DismissiblePageDismissDirection.none;
    Widget annotate({bool canGrow = false, bool canShrink = false}) =>
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: widget.semanticLabel,
          namesRoute:
              widget.namesRoute && widget.semanticLabel != null ? true : null,
          onDismiss: canDrag && (widget.sheet?.canDismiss ?? true)
              ? _arbiter.dismiss
              : null,
          onIncrease: canGrow ? () => _arbiter.step(larger: true) : null,
          onDecrease: canShrink ? () => _arbiter.step(larger: false) : null,
          child: child,
        );
    if (widget.sheet == null) return annotate();
    // Without a drag, these are how a sheet gets larger or smaller. They make it
    // a stop for screen readers, which needs a name.
    final canStep = canDrag && widget.semanticLabel != null;
    // The same widget again is not rebuilt, so moving the sheet costs nothing.
    ({bool canGrow, bool canShrink})? current;
    late Widget annotated;
    return ListenableBuilder(
      listenable: _arbiter,
      builder: (_, __) {
        final next = (
          canGrow: canStep && _arbiter.canStep(larger: true),
          canShrink: canStep && _arbiter.canStep(larger: false),
        );
        if (next != current) {
          current = next;
          annotated =
              annotate(canGrow: next.canGrow, canShrink: next.canShrink);
        }
        return annotated;
      },
    );
  }
}

/// Reports the size of its child whenever it is laid out.
class _PageSize extends SingleChildRenderObjectWidget {
  const _PageSize({required this.onLayout, super.child});

  final ValueChanged<Size> onLayout;

  @override
  _RenderPageSize createRenderObject(BuildContext context) =>
      _RenderPageSize(onLayout);

  @override
  void updateRenderObject(BuildContext context, _RenderPageSize renderObject) {
    renderObject.onLayout = onLayout;
  }
}

class _RenderPageSize extends RenderProxyBox {
  _RenderPageSize(this._onLayout);

  ValueChanged<Size> _onLayout;
  set onLayout(ValueChanged<Size> value) {
    _onLayout = value;
    // The space around the page may have changed without the page.
    if (hasSize) markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    _onLayout(size);
  }
}

/// A [ColoredBox] that lets touches through once its color is transparent.
class _PageBackground extends SingleChildRenderObjectWidget {
  const _PageBackground({required this.color, super.child});

  final Color color;

  @override
  _RenderPageBackground createRenderObject(BuildContext context) =>
      _RenderPageBackground(color);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPageBackground renderObject,
  ) {
    renderObject.color = color;
  }
}

class _RenderPageBackground extends RenderProxyBox {
  _RenderPageBackground(this._color);

  Color _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  @override
  bool hitTestSelf(Offset position) => _color.a > 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_color.a > 0 && !size.isEmpty) {
      context.canvas.drawRect(offset & size, Paint()..color = _color);
    }
    super.paint(context, offset);
  }
}

/// A [PanGestureRecognizer] that only accepts pointers, and trackpad gestures,
/// that start where `isInRegion` says a drag may start.
///
/// It claims a drag only for movement the page can follow: along the axis of
/// [direction] and accepted by `canFollow`, or any movement with
/// [DismissiblePageDismissDirection.all]. A plain pan also claims a drag for
/// moving sideways, or away from the only side the page leaves from, and takes
/// it from a list that needs the rest of it.
///
/// It stays a pan, rather than a vertical or horizontal drag recognizer, so
/// that [direction] can change during a drag, and so that it keeps the longer
/// pan slop: a child that pans still wins against the page.
class _RegionPanGestureRecognizer extends PanGestureRecognizer {
  _RegionPanGestureRecognizer({
    required this.isInRegion,
    required this.canFollow,
    required this.pointers,
  });

  final bool Function(Offset globalPosition) isInRegion;

  /// Kept up to date with the pointers this recognizer follows.
  final Set<int> pointers;

  /// Whether the page could follow a movement along its axis.
  final bool Function(Offset movement) canFollow;

  DismissiblePageDismissDirection direction =
      DismissiblePageDismissDirection.all;

  // How far the pointers moved along each axis of the page, in global pixels.
  // Signed, so moving back and forth does not add up.
  Offset _moved = Offset.zero;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      isInRegion(event.position) && super.isPointerAllowed(event);

  @override
  bool isPointerPanZoomAllowed(PointerPanZoomStartEvent event) =>
      isInRegion(event.position) && super.isPointerPanZoomAllowed(event);

  @override
  void handleEvent(PointerEvent event) {
    // Before super, which asks whether the distance is enough.
    if (event is PointerMoveEvent) {
      _addMovement(event, event.localDelta, event.localPosition);
    } else if (event is PointerPanZoomUpdateEvent) {
      _addMovement(
        event,
        event.localPanDelta,
        event.localPosition + event.localPan,
      );
    }
    super.handleEvent(event);
  }

  void _addMovement(PointerEvent event, Offset localDelta, Offset localEnd) {
    final transform = event.transform;
    final localToGlobal =
        transform == null ? null : Matrix4.tryInvert(transform);
    double globalDistance(Offset delta) =>
        PointerEvent.transformDeltaViaPositions(
          transform: localToGlobal,
          untransformedDelta: delta,
          untransformedEndPosition: localEnd,
        ).distance;
    _moved += Offset(
      globalDistance(Offset(localDelta.dx, 0)) * localDelta.dx.sign,
      globalDistance(Offset(0, localDelta.dy)) * localDelta.dy.sign,
    );
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) {
    bool isClaimedBy(Offset movement) =>
        movement.distance >
            computePanSlop(pointerDeviceKind, gestureSettings) &&
        canFollow(movement);
    return switch (direction) {
      DismissiblePageDismissDirection.all =>
        super.hasSufficientGlobalDistanceToAccept(
          pointerDeviceKind,
          deviceTouchSlop,
        ),
      DismissiblePageDismissDirection.vertical ||
      DismissiblePageDismissDirection.up ||
      DismissiblePageDismissDirection.down =>
        isClaimedBy(Offset(0, _moved.dy)),
      DismissiblePageDismissDirection.horizontal ||
      DismissiblePageDismissDirection.startToEnd ||
      DismissiblePageDismissDirection.endToStart =>
        isClaimedBy(Offset(_moved.dx, 0)),
      DismissiblePageDismissDirection.none => false,
    };
  }

  @override
  void startTrackingPointer(int pointer, [Matrix4? transform]) {
    super.startTrackingPointer(pointer, transform);
    pointers.add(pointer);
  }

  @override
  void stopTrackingPointer(int pointer) {
    pointers.remove(pointer);
    super.stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    super.didStopTrackingLastPointer(pointer);
    _moved = Offset.zero;
  }
}
