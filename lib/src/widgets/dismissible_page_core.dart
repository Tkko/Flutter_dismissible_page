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

  @override
  State<_DismissiblePageCore> createState() => _DismissiblePageCoreState();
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
    _arbiter.dragRegionTest = _isInDragRegion;
    _effectiveController._arbiter = widget.enabled ? _arbiter : null;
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
      (oldWidget.controller ?? _internalController)?._arbiter = null;
    }
    _arbiter.updateConfig(
      direction: widget.direction,
      gesture: widget.gesture,
      background: widget.background,
      borderRadius: widget.borderRadius,
      transform: widget.transform,
      motion: widget.motion,
    );
    if (oldWidget.enabled && !widget.enabled) {
      // Callbacks must not run mid-build, so settle the page after this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.enabled) _arbiter.reset();
      });
    }
    _effectiveController._arbiter = widget.enabled ? _arbiter : null;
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
    (widget.controller ?? _internalController)?._arbiter = null;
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
    return region.contains(onPage, size, Directionality.of(context));
  }

  // The pan of the page itself. A pointer that goes down outside the drag
  // region is not allowed, so it never enters the gesture arena and every
  // finger is judged on its own.
  GestureRecognizerFactory _panFactory(BuildContext context) {
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    return GestureRecognizerFactoryWithHandlers<_RegionPanGestureRecognizer>(
      () => _RegionPanGestureRecognizer(isInRegion: _isInDragRegion),
      (recognizer) {
        recognizer
          ..direction = widget.direction
          ..dragStartBehavior = widget.dragStartBehavior
          ..gestureSettings = gestureSettings
          ..onUpdate = _handlePanUpdate
          ..onEnd = _handlePanEnd
          ..onCancel = _handlePanCancel;
      },
    );
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    _arbiter.applyDelta(details.delta);
  }

  // Pointer velocities are finger speeds, while the page moves at
  // [dragSensitivity] times the finger; the arbiter works in page pixels.
  double _axisVelocity(Offset pixelsPerSecond, {bool fromFinger = true}) {
    final velocity = switch (widget.direction) {
      DismissiblePageDismissDirection.horizontal ||
      DismissiblePageDismissDirection.startToEnd ||
      DismissiblePageDismissDirection.endToStart =>
        pixelsPerSecond.dx,
      DismissiblePageDismissDirection.all =>
        _arbiter.offset.dx.abs() > _arbiter.offset.dy.abs()
            ? pixelsPerSecond.dx
            : pixelsPerSecond.dy,
      _ => pixelsPerSecond.dy,
    };
    return fromFinger ? velocity * widget.transform.dragSensitivity : velocity;
  }

  void _handlePanEnd(DragEndDetails details) {
    _arbiter.endDrag(velocity: _axisVelocity(details.velocity.pixelsPerSecond));
  }

  // Bouncing scrollables hand over to a spring when the finger lifts, and no
  // notification carries the release velocity, so it is estimated from the
  // deltas applied to the page.
  VelocityTracker _releaseTracker = VelocityTracker.withKind(
    PointerDeviceKind.touch,
  );

  void _applyScrollDelta(Offset delta, Duration? timeStamp) {
    if (!_arbiter.isDragging) {
      _releaseTracker = VelocityTracker.withKind(PointerDeviceKind.touch);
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
      ..endDrag();
  }

  void _handlePanCancel() {
    _arbiter.cancelDrag();
  }

  // Where the scrollable was when the finger went down. A pull only dismisses
  // the page when the gesture began at that edge: scrolling quickly to the top
  // and carrying on must not turn into a dismissal.
  bool _scrollBeganAtStart = false;
  bool _scrollBeganAtEnd = false;

  // Whether the gesture that started the scroll went down inside the drag
  // region. Decided once per scroll, from its own finger.
  bool _scrollInRegion = true;

  bool _isArmed(ScrollMetrics metrics) =>
      metrics.pixels < (metrics.minScrollExtent + metrics.maxScrollExtent) / 2
          ? _scrollBeganAtStart
          : _scrollBeganAtEnd;

  bool _onScrollNotification(ScrollNotification notification) {
    if (widget.direction == DismissiblePageDismissDirection.none) {
      return false;
    }

    if (notification.depth != 0) {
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

    if (notification is ScrollStartNotification) {
      final metrics = notification.metrics;
      _scrollBeganAtStart =
          metrics.pixels <= metrics.minScrollExtent + _kEdgeTolerance;
      _scrollBeganAtEnd =
          metrics.pixels >= metrics.maxScrollExtent - _kEdgeTolerance;
      final startDetails = notification.dragDetails;
      _scrollInRegion =
          startDetails == null || _isInDragRegion(startDetails.globalPosition);
      return false;
    }

    if (notification is OverscrollNotification) {
      if (!_scrollInRegion) return false;
      // Overscroll at the start edge reports a negative amount.
      final armed =
          notification.overscroll < 0 ? _scrollBeganAtStart : _scrollBeganAtEnd;
      if (!armed) return false;
      final physicalDelta = _physicalScrollDelta(
        -notification.overscroll,
        notification.metrics.axisDirection,
      );
      final delta = notification.metrics.axis == Axis.vertical
          ? Offset(0, physicalDelta)
          : Offset(physicalDelta, 0);
      if (_arbiter.isDeltaAllowed(delta)) {
        _applyScrollDelta(delta, notification.dragDetails?.sourceTimeStamp);
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final dragDetails = notification.dragDetails;
      if (dragDetails == null) {
        // Movement without a finger is the list's own spring or fling: the
        // finger has lifted. Settle the page now rather than letting the
        // spring drag it back to the origin.
        if (_arbiter.isDragging) {
          _arbiter.endDrag(
            velocity: _axisVelocity(
              _releaseTracker.getVelocity().pixelsPerSecond,
              fromFinger: false,
            ),
          );
        }
        return false;
      }

      if (!_scrollInRegion) return false;

      final isVertical = notification.metrics.axis == Axis.vertical;
      final currentCoord = isVertical ? _arbiter.offset.dy : _arbiter.offset.dx;

      // If page is currently offset, consume reverse scroll back towards origin
      if (currentCoord != 0) {
        final physicalDelta = _physicalScrollDelta(
          -(notification.scrollDelta ?? 0),
          notification.metrics.axisDirection,
        );
        final nextCoord =
            currentCoord + physicalDelta * _arbiter.dragSensitivity;
        if (currentCoord * nextCoord <= 0) {
          _settleAtOrigin(isVertical);
          return false;
        }
        final delta =
            isVertical ? Offset(0, physicalDelta) : Offset(physicalDelta, 0);
        _applyScrollDelta(delta, dragDetails.sourceTimeStamp);
        return false;
      }

      // Only a drag further out of range pulls the page. Pushing back into
      // range is the list recovering from its overscroll.
      final metrics = notification.metrics;
      final scrollDelta = notification.scrollDelta ?? 0;
      final isLeavingRange = metrics.pixels < metrics.minScrollExtent
          ? scrollDelta < 0
          : metrics.pixels > metrics.maxScrollExtent && scrollDelta > 0;
      if (isLeavingRange && _isArmed(metrics)) {
        if (_arbiter.isDeltaAllowed(dragDetails.delta)) {
          _applyScrollDelta(dragDetails.delta, dragDetails.sourceTimeStamp);
        }
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      if (_arbiter.isDragging || _arbiter.isOffsetNonZero) {
        // Fling velocity comes from the drag that ended the scroll, if any.
        final endVelocity = notification.dragDetails?.velocity.pixelsPerSecond;
        _arbiter.endDrag(
          velocity: endVelocity == null ? 0 : _axisVelocity(endVelocity),
        );
      }
      return false;
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    return _DismissibleScope(arbiter: _arbiter, child: _buildContent(context));
  }

  Widget _buildContent(BuildContext context) {
    final effectiveController = _effectiveController;
    final contentWithController = RepaintBoundary(
      key: _contentKey,
      child: PrimaryScrollController(
        controller: effectiveController,
        child: widget.contentBuilder(context, effectiveController),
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
        _arbiter.updateLayout(
          Size(constraints.maxWidth, constraints.maxHeight),
          Directionality.of(context),
        );

        final page = NotificationListener<ScrollNotification>(
          onNotification: _onScrollNotification,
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
                  if (hasRadius) {
                    content = ClipRRect(
                      borderRadius: BorderRadius.circular(details.radius),
                      clipBehavior:
                          details.radius > 0 ? Clip.antiAlias : Clip.none,
                      child: content,
                    );
                  }

                  Widget body = Transform(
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
                    final bgColor =
                        widget.background.resolveColor(details.progress);
                    if (bgColor != null && bgColor.a > 0) {
                      body = ColoredBox(
                        color: bgColor,
                        child: body,
                      );
                    }
                  }

                  return body;
                },
                child: contentWithController,
              ),
            ),
          ),
        );

        // Assistive technologies get the swipe-to-dismiss action, and the
        // page a label when it is given one.
        return Semantics(
          container: true,
          label: widget.semanticLabel,
          onDismiss: widget.direction == DismissiblePageDismissDirection.none
              ? null
              : _arbiter.dismiss,
          child: page,
        );
      },
    );
  }
}

/// A [PanGestureRecognizer] that only accepts pointers, and trackpad gestures,
/// that start where `isInRegion` says a drag may start.
///
/// It claims a drag only for movement the page can follow: along the axis of
/// [direction], or any movement with [DismissiblePageDismissDirection.all]. A
/// plain pan also claims a drag for moving sideways, and takes it from a list
/// that needs the rest of it.
///
/// It stays a pan, rather than a vertical or horizontal drag recognizer, so
/// that [direction] can change during a drag, and so that it keeps the longer
/// pan slop: a child that pans still wins against the page.
class _RegionPanGestureRecognizer extends PanGestureRecognizer {
  _RegionPanGestureRecognizer({required this.isInRegion});

  final bool Function(Offset globalPosition) isInRegion;

  DismissiblePageDismissDirection direction =
      DismissiblePageDismissDirection.all;

  // How far the pointers moved along each axis of the page, in global pixels.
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
    final slop = computePanSlop(pointerDeviceKind, gestureSettings);
    return switch (direction) {
      DismissiblePageDismissDirection.all =>
        super.hasSufficientGlobalDistanceToAccept(
          pointerDeviceKind,
          deviceTouchSlop,
        ),
      DismissiblePageDismissDirection.vertical ||
      DismissiblePageDismissDirection.up ||
      DismissiblePageDismissDirection.down =>
        _moved.dy.abs() > slop,
      DismissiblePageDismissDirection.horizontal ||
      DismissiblePageDismissDirection.startToEnd ||
      DismissiblePageDismissDirection.endToStart =>
        _moved.dx.abs() > slop,
      DismissiblePageDismissDirection.none => false,
    };
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    super.didStopTrackingLastPointer(pointer);
    _moved = Offset.zero;
  }
}
