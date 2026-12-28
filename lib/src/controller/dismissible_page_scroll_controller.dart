part of '../dismissible_page.dart';

// Scroll offsets follow the axis direction; page offsets follow screen coordinates.
double _physicalScrollDelta(double delta, AxisDirection direction) =>
    axisDirectionIsReversed(direction) ? -delta : delta;

// Whether a scrollable is bouncing past an edge. One that has all but settled
// counts as resting there.
bool _isBouncing(ScrollMetrics metrics) =>
    metrics.pixels < metrics.minScrollExtent - _kEdgeTolerance ||
    metrics.pixels > metrics.maxScrollExtent + _kEdgeTolerance;

// Whether a drag comes from a scrollbar thumb. A thumb moves the list by a
// multiple of the finger's movement, so the page cannot follow it. Unlike a
// finger on the list, it reports neither a time nor a device.
bool _isScrollbarDrag(DragStartDetails? details) =>
    details != null && details.sourceTimeStamp == null && details.kind == null;

/// A [ScrollController] that seamlessly bridges a scrollable widget
/// ([ListView], [CustomScrollView], [GridView], etc.) with a [DismissiblePage].
///
/// Automatically coordinates with [BouncingScrollPhysics] (iOS) and
/// [ClampingScrollPhysics] (Android) to preserve authentic scroll friction,
/// velocity, and spring simulations while enabling drag-to-dismiss.
///
/// A drag that code starts with [ScrollPosition.drag] moves the page only when
/// its [DragStartDetails] have a `kind` or a `sourceTimeStamp`. Without both it
/// counts as a scrollbar thumb, which only scrolls the list.
class DismissiblePageScrollController extends ScrollController {
  DismissiblePageScrollController({
    super.initialScrollOffset,
    super.keepScrollOffset,
    super.debugLabel,
  });

  _DismissibleArbiter? _arbiter;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _DismissiblePageScrollPosition(
      physics: physics,
      context: context,
      oldPosition: oldPosition,
      owner: this,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      debugLabel: debugLabel,
    );
  }

  // Flutter keeps the position of a list whose controller is replaced by
  // another one of the same type, and only attaches it to the new one.
  @override
  void attach(ScrollPosition position) {
    if (position is _DismissiblePageScrollPosition) position.changeOwner(this);
    super.attach(position);
  }
}

class _DismissiblePageScrollPosition extends ScrollPositionWithSingleContext {
  _DismissiblePageScrollPosition({
    required super.physics,
    required super.context,
    required this.owner,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  /// The controller this position belongs to, also after it was detached.
  DismissiblePageScrollController owner;

  _DismissibleArbiter? get _arbiter => owner._arbiter;

  /// Hands this position to [controller]. A page that it was dragging, and that
  /// does not come along, goes back: it would not hear of the drag's end.
  void changeOwner(DismissiblePageScrollController controller) {
    final previous = _arbiter;
    owner = controller;
    if (!_isDismissDragging || previous == null || previous == _arbiter) return;
    _isDismissDragging = false;
    previous.release(this);
    if (previous.driver == this) previous.cancelDrag();
  }

  bool _isDismissDragging = false;

  // Whether the last move of the finger was meant for the page, also when the
  // page did not follow: another finger holds it, or it waits for a
  // confirmation. Lifting the finger then does not fling the list.
  bool _lastMoveWasForPage = false;

  // Where the scrollable was when the finger went down. A pull only dismisses
  // the page when the gesture began at that edge: scrolling quickly to the top
  // and carrying on must not turn into a dismissal. A list that is grabbed
  // while it bounces past an edge counts as being at that edge.
  bool _dragBeganAtStart = false;
  bool _dragBeganAtEnd = false;

  // Whether the finger grabbed the list during a bounce. Quick flicks to the
  // edge can land there, so such a drag dismisses by distance, not by speed.
  bool _dragBeganInBounce = false;

  // Whether this drag began inside the page's drag region, and not on a
  // scrollbar. Decided per drag, from where its own finger went down, so other
  // fingers do not matter.
  bool _dragInRegion = true;

  // The pointer of this drag, or null when it is not known.
  int? _dragPointer;

  // Brings a list that was grabbed during a bounce back to its edge while the
  // finger moves the page. The finger's drag stays the scroll activity.
  AnimationController? _settling;

  void _settleUnderPage([double velocity = 0]) {
    if (_settling != null || !outOfRange) return;
    final simulation = physics.createBallisticSimulation(this, velocity);
    if (simulation == null) return;
    _settling = AnimationController.unbounded(vsync: context.vsync)
      ..addListener(_tickSettling)
      ..animateWith(simulation);
  }

  void _tickSettling() => setPixels(_settling!.value);

  void _stopSettling() {
    _settling?.dispose();
    _settling = null;
  }

  // The list follows the finger from where it is.
  void _scrollByFinger(double delta) {
    _stopSettling();
    _lastMoveWasForPage = false;
    super.applyUserOffset(delta);
  }

  @override
  void applyNewDimensions() {
    super.applyNewDimensions();
    // The edge may have moved.
    final settling = _settling;
    if (settling != null) {
      final velocity = settling.velocity;
      _stopSettling();
      _settleUnderPage(velocity);
    }
  }

  // Where this list was before its sheet was stretched, and where it is now
  // because of that.
  ({double before, double now})? _stretched;

  // A stretched sheet has a larger list, which ends sooner. A list that has to
  // move for that goes back with the sheet, unless it is scrolled meanwhile.
  @override
  bool correctForNewDimensions(
    ScrollMetrics oldPosition,
    ScrollMetrics newPosition,
  ) {
    if (_stretched?.now != pixels) _stretched = null;
    final isStretched = _arbiter?.isStretched ?? false;
    final before = _stretched?.before ?? pixels;
    if (activity!.isScrolling || !isStretched && _stretched == null) {
      _stretched = null;
      return super.correctForNewDimensions(oldPosition, newPosition);
    }
    final now = before.clamp(
      newPosition.minScrollExtent,
      newPosition.maxScrollExtent,
    );
    _stretched = isStretched ? (before: before, now: now) : null;
    if (now == pixels) return true;
    correctPixels(now);
    return false;
  }

  // Flutter replaces the position of a list, for example when its physics
  // change, and moves a drag in progress to the new one.
  @override
  void absorb(ScrollPosition other) {
    super.absorb(other);
    if (other is! _DismissiblePageScrollPosition ||
        other._arbiter != _arbiter) {
      return;
    }
    _dragBeganAtStart = other._dragBeganAtStart;
    _dragBeganAtEnd = other._dragBeganAtEnd;
    _dragBeganInBounce = other._dragBeganInBounce;
    _dragInRegion = other._dragInRegion;
    _dragPointer = other._dragPointer;
    _isDismissDragging = other._isDismissDragging;
    _lastMoveWasForPage = other._lastMoveWasForPage;
    other._isDismissDragging = false;
    _arbiter?.replaceSource(other, this);
    final settling = other._settling;
    if (settling != null) {
      final velocity = settling.velocity;
      other._stopSettling();
      _settleUnderPage(velocity);
    }
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _dragInRegion = !_isScrollbarDrag(details) &&
        (_arbiter?.isInDragRegion(details.globalPosition) ?? true);
    _dragPointer = _arbiter?.pointerLocator?.call(details.globalPosition);
    _dragBeganAtStart = pixels <= minScrollExtent + _kEdgeTolerance;
    _dragBeganAtEnd = pixels >= maxScrollExtent - _kEdgeTolerance;
    _dragBeganInBounce = _isBouncing(this);
    // Bouncing physics add the speed of the bounce to the release velocity,
    // which would push the page. A null activity only drops that speed.
    if (_arbiter != null && outOfRange) super.beginActivity(null);
    return super.drag(details, dragCancelCallback);
  }

  @override
  void pointerScroll(double delta) {
    final scroll = _physicalScrollDelta(delta, axisDirection);
    final arbiter = _arbiter;
    if (arbiter != null &&
        arbiter.takesWheel(
          axis == Axis.vertical ? Offset(0, scroll) : Offset(scroll, 0),
        )) {
      arbiter.handleWheel();
    } else {
      super.pointerScroll(delta);
    }
  }

  @override
  void applyUserOffset(double delta) {
    final arbiter = _arbiter;
    if (arbiter == null ||
        arbiter.direction == DismissiblePageDismissDirection.none ||
        !_dragInRegion) {
      _scrollByFinger(delta);
      return;
    }

    final isVertical = axis == Axis.vertical;
    final currentCoord = _physicalScrollDelta(
      isVertical ? arbiter.offset.dy : arbiter.offset.dx,
      axisDirection,
    );
    final sensitivity = arbiter.dragSensitivity;

    // A page past its origin on a side it cannot be dragged to only goes home.
    // Moving on that way scrolls the list.
    if (currentCoord * delta > 0 && arbiter.isOnForbiddenSide(axis)) {
      if (_isDismissDragging) {
        _isDismissDragging = false;
        arbiter.release(this);
        if (arbiter.driver == this) arbiter.endDrag(canDismiss: false);
      }
      _scrollByFinger(delta);
      return;
    }

    // A sheet can rest below fully open while its list is scrolled, for example
    // after the keyboard closed. Pulling it further out then scrolls the list
    // back first, as it does in a sheet that is fully open.
    if (arbiter._sheet != null &&
        currentCoord * delta > 0 &&
        !_isDismissDragging &&
        !(delta > 0 ? _dragBeganAtStart : _dragBeganAtEnd)) {
      _scrollByFinger(delta);
      return;
    }

    // 1. If page is currently offset away from origin:
    // Any reverse drag must return the page to origin first (Fixes Issue #36)
    if (currentCoord != 0) {
      _lastMoveWasForPage = true;
      _settleUnderPage();
      // Another finger can hold the page, which moves only with that one. This
      // drag takes over when that finger lifts, so its end counts from now on.
      _isDismissDragging = true;
      if (!arbiter.claim(this, _dragPointer)) return;
      // Touching a displaced page (also one still rebounding) takes it over
      // before anything else, which stops the rebound animation. A page that
      // is leaving, or held by a pending confirmation, does not move.
      arbiter.startDrag();
      if (!arbiter.isDragging) return;
      final isReversing =
          (currentCoord > 0 && delta < 0) || (currentCoord < 0 && delta > 0);
      if (isReversing) {
        final neededDelta = -currentCoord / sensitivity;
        if (delta.abs() >= neededDelta.abs()) {
          // Reached or crossed origin: reset coordinate to 0 and pass leftover to list!
          final leftover = delta - neededDelta;
          arbiter.setOffset(
            isVertical
                ? Offset(arbiter.offset.dx, 0)
                : Offset(0, arbiter.offset.dy),
          );
          // The page is home again; the rest of the gesture belongs to the list.
          _isDismissDragging = false;
          _lastMoveWasForPage = false;
          _stopSettling();
          arbiter.endDrag(canDismiss: false);
          if (leftover != 0.0) {
            applyUserOffset(leftover);
          }
          return;
        }
      }

      // Absorb into page drag.
      final physicalDelta = _physicalScrollDelta(delta, axisDirection);
      final offsetDelta =
          isVertical ? Offset(0, physicalDelta) : Offset(physicalDelta, 0);
      arbiter.applyDelta(offsetDelta);
      return;
    }

    // 2. At edges (top or bottom):
    // The list scrolls up to the edge and the page takes what is beyond it, so
    // bouncing physics never overscroll underneath a displaced page.
    final isArmed = delta > 0 ? _dragBeganAtStart : _dragBeganAtEnd;
    final toEdge = delta > 0
        ? max(pixels - minScrollExtent, 0.0)
        : min(pixels - maxScrollExtent, 0.0);
    final beyondEdge = delta - toEdge;

    if (isArmed && beyondEdge * delta > 0) {
      final physicalDelta = _physicalScrollDelta(beyondEdge, axisDirection);
      final offsetDelta =
          isVertical ? Offset(0, physicalDelta) : Offset(physicalDelta, 0);
      if (arbiter.isDeltaAllowed(offsetDelta) &&
          !arbiter.isHeldByOther(this) &&
          arbiter.claim(this, _dragPointer)) {
        if (toEdge != 0) {
          _scrollByFinger(toEdge);
        }
        _settleUnderPage();
        _isDismissDragging = true;
        _lastMoveWasForPage = true;
        arbiter
          ..startDrag()
          ..applyDelta(offsetDelta);
        return;
      }
    }

    _scrollByFinger(delta);
  }

  // The finger's drag ends in [goBallistic]. Any other activity that replaces
  // it comes from code, such as jumpTo or animateTo: the list no longer follows
  // the finger, so the page goes back instead of being released.
  @override
  void beginActivity(ScrollActivity? newActivity) {
    if (newActivity != null) {
      _stopSettling();
      _lastMoveWasForPage = false;
    }
    if (_isDismissDragging &&
        newActivity != null &&
        newActivity is! DragScrollActivity) {
      _isDismissDragging = false;
      final arbiter = _arbiter?..release(this);
      if (arbiter?.driver == this) arbiter?.cancelDrag();
    }
    super.beginActivity(newActivity);
  }

  @override
  void goBallistic(double velocity) {
    final wasDismissDragging = _isDismissDragging;
    final lastMoveWasForPage = _lastMoveWasForPage;
    final settlingVelocity = _settling?.velocity ?? 0;
    _isDismissDragging = false;
    final arbiter = _arbiter?..release(this);
    if (wasDismissDragging &&
        arbiter != null &&
        arbiter.isDragging &&
        arbiter.driver == this) {
      final pointer = _dragPointer;
      if (pointer != null && (arbiter.isPointerDown?.call(pointer) ?? false)) {
        // The finger is still down: the list stopped being scrollable, for
        // example because it got shorter, and dropped the drag.
        if (!arbiter.handOver()) arbiter.cancelDrag();
      } else {
        // The velocity is the finger's; the arbiter works in page pixels.
        final pageVelocity = _physicalScrollDelta(-velocity, axisDirection) *
            arbiter.dragSensitivity;
        arbiter.endDrag(
          velocity: axis == Axis.vertical
              ? Offset(0, pageVelocity)
              : Offset(pageVelocity, 0),
          canFling: !_dragBeganInBounce,
        );
      }
    } else if (!lastMoveWasForPage) {
      super.goBallistic(velocity);
      return;
    }

    if (outOfRange) {
      // Still on its way back to the edge, which it finishes by itself.
      super.goBallistic(settlingVelocity);
    } else {
      beginActivity(IdleScrollActivity(this));
    }
  }

  @override
  void dispose() {
    _stopSettling();
    if (_isDismissDragging) {
      _isDismissDragging = false;
      final arbiter = _arbiter?..release(this);
      if (arbiter?.driver == this) arbiter?.cancelDrag();
    }
    super.dispose();
  }
}
