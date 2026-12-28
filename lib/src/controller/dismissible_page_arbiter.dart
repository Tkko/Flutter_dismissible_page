part of '../dismissible_page.dart';

enum _FlingDirection { outward, inward, none }

/// Manages and coordinates the drag and dismiss state for a [DismissiblePage].
///
/// Follows Single Responsibility Principle (SRP) by isolating state calculations,
/// directional constraints, and offset transformations from rendering.
class _DismissibleArbiter extends ChangeNotifier {
  _DismissibleArbiter({
    required this.direction,
    required this.gesture,
    required this.background,
    required this.borderRadius,
    required this.transform,
    required this.motion,
    required this.onDismissed,
    required TickerProvider vsync,
    this.onDragStart,
    this.onDragEnd,
    this.onDragCancel,
    this.onDragUpdate,
    this.onDragEvent,
    this.onWillDismiss,
    this.onDismissStart,
  }) : assert(
          _validThresholds(gesture.dismissThresholds),
          'Dismiss thresholds must be between 0.0 and 1.0',
        ) {
    _animationController = AnimationController.unbounded(vsync: vsync)
      ..addListener(_handleAnimationTick)
      ..addStatusListener(_handleAnimationStatus);
  }

  DismissiblePageDismissDirection direction;
  DismissiblePageGesture gesture;
  DismissiblePageBackground background;
  DismissiblePageRadius borderRadius;
  DismissiblePageTransform transform;
  DismissiblePageMotion motion;

  VoidCallback onDismissed;
  VoidCallback? onDragStart;
  VoidCallback? onDragEnd;
  VoidCallback? onDragCancel;
  ValueChanged<DismissiblePageDragUpdateDetails>? onDragUpdate;
  ValueChanged<DismissiblePageEvent>? onDragEvent;
  FutureOr<bool> Function()? onWillDismiss;
  VoidCallback? onDismissStart;

  double get minScale => transform.minScale;
  double get maxTransformValue => transform.maxTransformValue;
  double get dragSensitivity => transform.dragSensitivity;
  Map<DismissiblePageSide, double> get dismissThresholds =>
      gesture.dismissThresholds;

  /// Tells whether a drag starting at a global position lies inside
  /// [DismissiblePageGesture.dragRegion]. Set by the widget that knows where
  /// the page is on screen.
  bool Function(Offset globalPosition)? dragRegionTest;

  /// Whether a drag starting at [globalPosition] may move the page.
  bool isInDragRegion(Offset globalPosition) =>
      dragRegionTest?.call(globalPosition) ?? true;

  late final AnimationController _animationController;

  Offset _dragOffset = Offset.zero;

  // Null for a page, which rests at its origin only.
  _SheetStops? _sheet;
  int _stop = 0;

  /// Where the page rests, or will once it is released or stops moving.
  Offset get restOffset {
    final sheet = _sheet;
    return sheet == null
        ? Offset.zero
        : sheet.toward * sheet.stops[_stop].offset;
  }

  /// Whether the page is not where it rests. A sheet can rest away from its
  /// origin, see [isOffsetNonZero].
  bool get isAwayFromRest => _dragOffset != restOffset;

  /// The index of the current stop of a sheet, 0 when it is fully open.
  int get stop => _stop;

  /// The detent of the current stop, or null for a sheet without detents.
  DismissibleSheetDetent? get detent => _sheet?.stops[_stop].detent;

  /// Sets where a sheet rests. The first time, it is put at [initial].
  void updateSheet(_SheetStops? sheet, {DismissibleSheetDetent? initial}) {
    final old = _sheet;
    if (sheet == null || old == sheet) return;
    final current = old == null ? initial : detent;
    _sheet = sheet;
    _details = null;
    final index = sheet.stops.indexWhere((stop) => stop.detent == current);
    if (index >= 0) {
      _stop = index;
    } else {
      // Offsets count from fully open, which can be another size now, so this
      // goes by what is visible.
      final visible = _sheetSize(sheet) - sheet.along(_dragOffset);
      _stop = sheet.nearest(sheet.extent - visible);
    }
    if (isBusy) {
      if (_isDragging && old != null) _keepInPlace(old, sheet);
      return;
    }
    if (isAnimating) {
      // The keyboard changes the space with every frame. The sheet keeps its
      // speed, or it would stand still until the keyboard does.
      final hasMoved = old != null && _keepInPlace(old, sheet);
      if (!hasMoved && _animationTargetOffset == restOffset) return;
      _afterBuild(() {
        if (isBusy) return;
        final velocity = isAnimating
            ? (_animationTargetOffset - _animationStartOffset) *
                _animationController.velocity
            : Offset.zero;
        // It can be there already, and then nothing else ends the old one.
        _animationController.stop();
        _animateTo(restOffset, velocity);
      });
    } else if (isAwayFromRest) {
      _dragOffset = restOffset;
      if (old != null) _afterBuild(notifyListeners);
    }
  }

  // Offsets count from fully open. When the app gives a sheet that is dragged or
  // moves other detents, that can be another size, but the sheet stays where it
  // is on the screen. Returns whether its offset had to change for that.
  bool _keepInPlace(_SheetStops old, _SheetStops sheet) {
    // Another space, as with the keyboard, moves the edge of the sheet as well.
    if (old.space != sheet.space || old.toward != sheet.toward) return false;
    if (sheet.extent == 0 || old.extent == sheet.extent) return false;
    final visible = _sheetSize(sheet) - sheet.along(_dragOffset);
    _dragOffset = sheet.toward * max(0, sheet.extent - visible);
    _afterBuild(notifyListeners);
    return true;
  }

  /// Moves a sheet to the stop at [index]. A drag in progress is cancelled. One
  /// that has left but was not removed comes back.
  void animateToStop(int index) {
    final sheet = _sheet;
    if (sheet == null || _isConfirming) return;
    if (_isExiting) {
      if (isAnimating || (isRouteLeaving?.call() ?? false)) return;
      _isExiting = false;
    }
    _stop = index.clamp(0, sheet.stops.length - 1);
    if (_isDragging) _ignoredPointers = {...?pointersDown?.call()};
    _dropDrag();
    if (isAwayFromRest) {
      animateToRest();
    } else {
      _animationController.stop();
      notifyListeners();
    }
  }

  /// Moves a sheet to the next larger size, or the next smaller one. Detents
  /// that are limited to the same size count as one.
  void step({required bool larger}) {
    final index = _neighbor(larger: larger);
    if (index >= 0) animateToStop(index);
  }

  /// Whether there is a size to [step] to.
  bool canStep({required bool larger}) => _neighbor(larger: larger) >= 0;

  int _neighbor({required bool larger}) {
    final sheet = _sheet;
    if (sheet == null) return -1;
    final current = sheet.stops[_stop].offset;
    return larger
        ? sheet.stops.lastIndexWhere((stop) => stop.offset < current)
        : sheet.stops.indexWhere((stop) => stop.offset > current);
  }

  /// Whether the last wheel event was inside the drag region. A list is told of
  /// a wheel without its position, but only after the page around it.
  bool isWheelInRegion = true;

  /// Whether a mouse wheel that scrolls by [scroll] is for a sheet. Like a drag,
  /// it opens the sheet before it scrolls a list.
  bool takesWheel(Offset scroll) {
    final sheet = _sheet;
    return sheet != null &&
        isWheelInRegion &&
        direction != DismissiblePageDismissDirection.none &&
        sheet.along(scroll) > 0 &&
        sheet.along(_dragOffset) > 0;
  }

  /// Opens a sheet by one detent for a wheel that it takes. One that turns
  /// while the sheet still moves does nothing more.
  void handleWheel() {
    if (!isBusy && !isAnimating) step(larger: true);
  }

  /// Whether a sheet rests at, or goes to, a larger size than its smallest.
  bool get isExpanded {
    final sheet = _sheet;
    return sheet != null &&
        !_isExiting &&
        sheet.stops[_stop].offset < sheet.lowest;
  }

  /// How much of a sheet its detents hide. Leaving the screen adds nothing.
  double get hiddenExtent {
    final sheet = _sheet;
    return sheet == null
        ? 0
        : sheet.along(_dragOffset).clamp(0, sheet.lowest).toDouble();
  }

  /// How much narrower than its layout a sheet is now, on its left and right.
  double get inset {
    final sheet = _sheet;
    return sheet == null ? 0 : sheet.insetAt(sheet.along(_dragOffset));
  }

  /// Whether a sheet is pulled past fully open, or moves back from there.
  bool get isStretched {
    final sheet = _sheet;
    return sheet != null && sheet.along(_dragOffset) < 0;
  }

  /// Whether a sheet that is fully open can be stretched by [movement].
  bool canStretch(Offset movement) {
    final sheet = _sheet;
    return sheet != null && sheet.canStretch && sheet.along(movement) < 0;
  }

  // The pointers that were down when code took the sheet from a drag. They do
  // not move it again until they lift.
  Set<int> _ignoredPointers = const {};

  /// Whether [pointer] lost the sheet to code, see [animateToStop].
  bool isIgnored(int? pointer) => _ignoredPointers.contains(pointer);

  /// The pointers that are down on the page. Set by the widget that tracks them.
  Iterable<int> Function()? pointersDown;

  // Ends a drag because code moves the page.
  void _dropDrag() {
    if (!_isDragging) return;
    _isDragging = false;
    _lockedAxis = null;
    _fireDragCancel();
    _notifyDragEnded();
  }

  /// Called when the page has left the screen.
  VoidCallback? onExited;
  Offset _animationStartOffset = Offset.zero;
  Offset _animationTargetOffset = Offset.zero;
  bool _isPastThreshold = false;
  bool _isExiting = false;
  bool _isDisposed = false;
  // Counts confirmations asked of [onWillDismiss], so that an answer to a
  // question that has since been abandoned is ignored.
  int _confirmation = 0;
  bool _isConfirming = false;
  Axis? _lockedAxis;
  DismissiblePageDragUpdateDetails? _details;
  bool _isDragging = false;
  Size _layoutSize = Size.zero;
  Size _exitSize = Size.zero;
  // The space of the sheet when [_layoutSize] was measured.
  double _layoutSpace = 0;
  TextDirection _textDirection = TextDirection.ltr;

  bool get isDragging => _isDragging;

  /// Tells whether the page's route was popped or removed and is only still
  /// there for its transition. Set by the widget that knows the route.
  bool Function()? isRouteLeaving;

  /// What moves the page in the current drag: the page's own pan, or one
  /// scrollable. It keeps the page until it lets go, so nothing else that moves
  /// or is released meanwhile affects the page.
  Object? get driver => _driver;
  Object? _driver;

  /// The pointer behind [driver], or null when it is not known.
  int? get driverPointer => _driverPointer;
  int? _driverPointer;

  /// Finds the pointer of a drag reported at a global position. Set by the
  /// widget that tracks the pointers.
  int? Function(Offset globalPosition)? pointerLocator;

  /// Tells whether a pointer is still down. Set by the same widget.
  bool Function(int pointer)? isPointerDown;

  // What else tried to move the page while the driver held it, with its pointer.
  final Map<Object, int> _waiting = {};

  /// Whether something other than [source] holds the page.
  bool isHeldByOther(Object source) =>
      _isDragging && _driver != null && _driver != source;

  /// Makes [source], moved by [pointer], the [driver]. Returns false when
  /// something else already holds the page. [source] is then next in line, until
  /// it lets go with [release]. A pointer that [isIgnored] claims nothing.
  bool claim(Object source, int? pointer) {
    if (isIgnored(pointer)) return false;
    if (isHeldByOther(source)) {
      if (pointer != null) _waiting[source] = pointer;
      return false;
    }
    if (!_isDragging || _driver == null) {
      _waiting.clear();
      _driver = source;
      _driverPointer = pointer;
    }
    return true;
  }

  /// Puts [source] in the place of [old], which it replaces during a drag.
  void replaceSource(Object old, Object source) {
    if (_driver == old) _driver = source;
    final pointer = _waiting.remove(old);
    if (pointer != null) _waiting[source] = pointer;
  }

  /// Takes [source] out of the line for the page.
  void release(Object source) => _waiting.remove(source);

  /// Gives a displaced page to another finger that drags on it, if there is one.
  /// The drag goes on, so neither an end nor a start is reported.
  bool handOver() {
    if (!_isDragging || !isAwayFromRest) return false;
    _waiting.removeWhere(
      (source, pointer) => !(isPointerDown?.call(pointer) ?? false),
    );
    if (_waiting.isEmpty) return false;
    final next = _waiting.entries.first;
    _waiting.remove(next.key);
    _driver = next.key;
    _driverPointer = next.value;
    return true;
  }

  /// Whether the page is leaving the screen.
  bool get isDismissing => _isExiting;

  /// Whether the page is in use: dragged, waiting for a confirmation, or
  /// leaving.
  bool get isBusy => _isDragging || _isConfirming || _isExiting;
  bool get isAnimating => _animationController.isAnimating;
  bool get isOffsetNonZero => _dragOffset != Offset.zero;
  Offset get offset => _dragOffset;

  /// Tells how large the page is, and how far it has to move to be off-screen.
  void updateLayout(Size size, Size exitSize) {
    _exitSize = exitSize;
    final sheet = _sheet;
    final oldSpace = _layoutSpace;
    _layoutSpace = sheet?.space ?? 0;
    if (_layoutSize == size) return;
    final oldSize = _layoutSize;
    _layoutSize = size;
    _details = null;
    if (sheet != null && _isExiting) {
      final change = size - oldSize as Offset;
      // The keyboard also moves the edge that a bottom sheet is at.
      final edge = sheet.toward.dy > 0 ? _layoutSpace - oldSpace : 0;
      _updateSheetExit(
        sheet,
        (sheet.toward.dx == 0 ? change.dy : change.dx) - edge,
      );
    }
    // The effects of a displaced page depend on its size, and so does how much
    // of a sheet is visible.
    if (isOffsetNonZero || _sheet != null) _afterBuild(notifyListeners);
  }

  // A sheet can change its size while it leaves: its content does, or the
  // keyboard closes. It goes on from where it is on the screen, which is [moved]
  // further from fully open now, and still has to get off-screen in time.
  void _updateSheetExit(_SheetStops sheet, double moved) {
    final remaining = 1 - _animationController.value;
    if (!isAnimating || remaining <= 0) {
      _dragOffset = _sheetExit(sheet, _dragOffset);
      _animationStartOffset = _animationTargetOffset = _dragOffset;
      return;
    }
    _dragOffset = sheet.toward * max(0, sheet.along(_dragOffset) + moved);
    _animationTargetOffset = _sheetExit(sheet, _dragOffset);
    _animationStartOffset = _animationTargetOffset -
        (_animationTargetOffset - _dragOffset) / remaining;
  }

  void updateTextDirection(TextDirection textDirection) {
    if (_textDirection == textDirection) return;
    _textDirection = textDirection;
    _details = null;
  }

  static bool _validThresholds(Map<DismissiblePageSide, double> thresholds) =>
      thresholds.values.every((value) => value >= 0 && value <= 1);

  /// Applies new configuration in place so an active drag or rebound
  /// survives rebuilds of the owning widget.
  void updateConfig({
    required DismissiblePageDismissDirection direction,
    required DismissiblePageGesture gesture,
    required DismissiblePageBackground background,
    required DismissiblePageRadius borderRadius,
    required DismissiblePageTransform transform,
    required DismissiblePageMotion motion,
  }) {
    assert(
      _validThresholds(gesture.dismissThresholds),
      'Dismiss thresholds must be between 0.0 and 1.0',
    );
    this.direction = direction;
    this.gesture = gesture;
    this.background = background;
    this.borderRadius = borderRadius;
    this.transform = transform;
    this.motion = motion;
    _details = null;
  }

  void updateCallbacks({
    required VoidCallback onDismissed,
    VoidCallback? onDragStart,
    VoidCallback? onDragEnd,
    VoidCallback? onDragCancel,
    ValueChanged<DismissiblePageDragUpdateDetails>? onDragUpdate,
    ValueChanged<DismissiblePageEvent>? onDragEvent,
    FutureOr<bool> Function()? onWillDismiss,
    VoidCallback? onDismissStart,
  }) {
    this.onDismissed = onDismissed;
    this.onDragStart = onDragStart;
    this.onDragEnd = onDragEnd;
    this.onDragCancel = onDragCancel;
    this.onDragUpdate = onDragUpdate;
    this.onDragEvent = onDragEvent;
    this.onWillDismiss = onWillDismiss;
    this.onDismissStart = onDismissStart;
  }

  void _fireDragStart() {
    onDragStart?.call();
    onDragEvent?.call(const DismissiblePageDragStartEvent());
  }

  void _fireDragEnd() {
    onDragEnd?.call();
    onDragEvent?.call(const DismissiblePageDragEndEvent());
  }

  void _fireDragCancel() {
    onDragCancel?.call();
    onDragEvent?.call(const DismissiblePageDragCancelEvent());
  }

  double get progress {
    if (_layoutSize.isEmpty) return 0;
    final sheet = _sheet;
    if (sheet != null) {
      return _sheetDismissRatio(sheet).clamp(0, 1);
    }
    if (maxTransformValue == 0) {
      return _dragOffset == Offset.zero ? 0 : 1;
    }

    final normalizedX =
        (_dragOffset.dx.abs() / _layoutSize.width) / maxTransformValue;
    final normalizedY =
        (_dragOffset.dy.abs() / _layoutSize.height) / maxTransformValue;

    switch (direction) {
      case DismissiblePageDismissDirection.horizontal:
      case DismissiblePageDismissDirection.startToEnd:
      case DismissiblePageDismissDirection.endToStart:
        return normalizedX.clamp(0, 1);
      case DismissiblePageDismissDirection.vertical:
      case DismissiblePageDismissDirection.up:
      case DismissiblePageDismissDirection.down:
        return normalizedY.clamp(0, 1);
      case DismissiblePageDismissDirection.all:
        return max(normalizedX, normalizedY).clamp(0, 1);
      case DismissiblePageDismissDirection.none:
        return 0;
    }
  }

  // How far a sheet is past its smallest stop, as a fraction of what is visible
  // of it there. Negative above that stop.
  double _sheetDismissRatio(_SheetStops sheet) {
    final visible = _sheetSize(sheet) - sheet.lowest;
    if (visible <= 0) return 0;
    return (sheet.along(_dragOffset) - sheet.lowest) / visible;
  }

  double _sheetSize(_SheetStops sheet) =>
      sheet.toward.dx == 0 ? _layoutSize.height : _layoutSize.width;

  double get radius => borderRadius.resolveRadius(progress);
  double get scale => lerpDouble(1, minScale, progress)!;
  double get opacity {
    final color = background.resolveColor(progress);
    if (color == null) return (1.0 - progress).clamp(0.0, 1.0);
    return color.a;
  }

  /// Snapshot of the current drag state, computed once per offset change.
  DismissiblePageDragUpdateDetails get currentDetails =>
      _details ??= DismissiblePageDragUpdateDetails(
        offset: _dragOffset,
        progress: progress,
        radius: radius,
        opacity: opacity,
        scale: scale,
        willDismiss: _hasReachedDismissThreshold,
      );

  void _publish(Offset newOffset) {
    _dragOffset = newOffset;
    _details = null;
    _tickThresholdHaptics();
    onDragUpdate?.call(currentDetails);
    onDragEvent?.call(DismissiblePageDragUpdateEvent(currentDetails));
    notifyListeners();
  }

  // Tells listeners that [isDragging] changed without the page moving. A list
  // that changes or goes away ends the drag while widgets are being built or
  // laid out, when listeners must not rebuild.
  void _notifyDragEnded() {
    _afterBuild(notifyListeners);
  }

  void _afterBuild(VoidCallback callback) {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) {
        if (!_isDisposed) callback();
      });
    } else {
      callback();
    }
  }

  void setOffset(Offset newOffset) {
    if (newOffset == _dragOffset) return;
    _publish(newOffset);
  }

  void startDrag() {
    if (_isDragging || _isConfirming || _isExiting) return;
    if (_animationController.isAnimating) {
      _animationController.stop();
    }
    _isDragging = true;
    _isPastThreshold = _hasReachedDismissThreshold;
    _fireDragStart();
    notifyListeners();
  }

  /// Evaluates whether a delta can be consumed in the configured direction.
  bool isDeltaAllowed(Offset delta) {
    if (direction == DismissiblePageDismissDirection.none) return false;
    if (direction == DismissiblePageDismissDirection.all) return true;

    final isHorizontal =
        direction == DismissiblePageDismissDirection.horizontal ||
            direction == DismissiblePageDismissDirection.startToEnd ||
            direction == DismissiblePageDismissDirection.endToStart;

    if (isHorizontal) {
      if (delta.dx == 0) return false;
      switch (direction) {
        case DismissiblePageDismissDirection.horizontal:
          return true;
        case DismissiblePageDismissDirection.startToEnd:
          return _textDirection == TextDirection.ltr
              ? delta.dx > 0
              : delta.dx < 0;
        case DismissiblePageDismissDirection.endToStart:
          return _textDirection == TextDirection.ltr
              ? delta.dx < 0
              : delta.dx > 0;
        default:
          return false;
      }
    } else {
      if (delta.dy == 0) return false;
      switch (direction) {
        case DismissiblePageDismissDirection.vertical:
          return true;
        case DismissiblePageDismissDirection.down:
          return delta.dy > 0;
        case DismissiblePageDismissDirection.up:
          return delta.dy < 0;
        default:
          return false;
      }
    }
  }

  /// Whether the page is displaced along [axis] to a side it cannot be dragged
  /// to. A rebound that overshoots brings it there.
  bool isOnForbiddenSide(Axis axis) {
    final coordinate = axis == Axis.vertical
        ? Offset(0, _dragOffset.dy)
        : Offset(_dragOffset.dx, 0);
    return coordinate != Offset.zero && !isDeltaAllowed(coordinate);
  }

  // The part of [delta] that moves a coordinate that may only be positive, or
  // only negative when [sign] is -1. One that is on the other side can only
  // move back.
  static double _oneWayDelta(double current, double delta, int sign) {
    final position = current * sign;
    return (max(position + delta * sign, min(position, 0)) - position) * sign;
  }

  /// Applies a drag delta constrained to allowed axes.
  void applyDelta(Offset delta) {
    if (_isConfirming || _isExiting) return;
    var effectiveDelta = delta * dragSensitivity;
    final sheet = _sheet;
    if (sheet != null && direction != DismissiblePageDismissDirection.none) {
      final position = sheet.along(_dragOffset);
      final moved =
          sheet.drag(position, sheet.along(effectiveDelta)) - position;
      if (moved == 0) return;
      if (!_isDragging) startDrag();
      _publish(_dragOffset + sheet.toward * moved);
      return;
    }

    switch (direction) {
      case DismissiblePageDismissDirection.vertical:
        effectiveDelta = Offset(0, effectiveDelta.dy);
      case DismissiblePageDismissDirection.down:
        effectiveDelta =
            Offset(0, _oneWayDelta(_dragOffset.dy, effectiveDelta.dy, 1));
      case DismissiblePageDismissDirection.up:
        effectiveDelta =
            Offset(0, _oneWayDelta(_dragOffset.dy, effectiveDelta.dy, -1));
      case DismissiblePageDismissDirection.horizontal:
        effectiveDelta = Offset(effectiveDelta.dx, 0);
      case DismissiblePageDismissDirection.startToEnd:
        final sign = _textDirection == TextDirection.ltr ? 1 : -1;
        effectiveDelta =
            Offset(_oneWayDelta(_dragOffset.dx, effectiveDelta.dx, sign), 0);
      case DismissiblePageDismissDirection.endToStart:
        final sign = _textDirection == TextDirection.ltr ? -1 : 1;
        effectiveDelta =
            Offset(_oneWayDelta(_dragOffset.dx, effectiveDelta.dx, sign), 0);
      case DismissiblePageDismissDirection.all:
        if (gesture.lockAxis && effectiveDelta != Offset.zero) {
          _lockedAxis ??= effectiveDelta.dx.abs() > effectiveDelta.dy.abs()
              ? Axis.horizontal
              : Axis.vertical;
          effectiveDelta = _lockedAxis == Axis.horizontal
              ? Offset(effectiveDelta.dx, 0)
              : Offset(0, effectiveDelta.dy);
        }
      case DismissiblePageDismissDirection.none:
        return;
    }

    if (effectiveDelta == Offset.zero) return;

    if (!_isDragging) startDrag();

    _publish(_dragOffset + effectiveDelta);
  }

  /// Ends the drag. [velocity] is the release velocity, in the same pixels per
  /// second as the page [offset]. Another finger that
  /// drags on the page takes it over instead.
  ///
  /// Without [canFling] an outward fling does not dismiss the page by itself:
  /// it has to be past its dismiss threshold. Without [canDismiss] the page
  /// goes back, wherever it is: the finger brought it home along its axis.
  void endDrag({
    Offset velocity = Offset.zero,
    bool canFling = true,
    bool canDismiss = true,
  }) {
    if (!_isDragging || handOver()) return;
    _isDragging = false;
    _lockedAxis = null;

    final axisVelocity = _isHorizontalAxis ? velocity.dx : velocity.dy;
    final shouldDismiss = canDismiss &&
        switch (_flingDirection(velocity)) {
          _FlingDirection.outward => canFling || _hasReachedDismissThreshold,
          _FlingDirection.inward => false,
          _FlingDirection.none => _hasReachedDismissThreshold,
        };

    final sheet = _sheet;
    if (shouldDismiss &&
        isOffsetNonZero &&
        (sheet == null || sheet.canDismiss)) {
      if (sheet != null) _stop = sheet.stops.length - 1;
      _fireDragEnd();
      _notifyDragEnded();
      _confirmDismiss(
        onConfirmed: (resumedVelocity) {
          exitDuration = _exitFor(resumedVelocity).duration;
          onDismissStart?.call();
          if (motion.continueOnDismiss) {
            _isExiting = true;
            animateOut(resumedVelocity);
          }
          onDismissed();
        },
        onDenied: (resumedVelocity) {
          if (isAwayFromRest) animateToRest(resumedVelocity);
        },
        velocity: axisVelocity,
      );
    } else {
      if (sheet != null) {
        final position = sheet.along(_dragOffset);
        final speed = sheet.along(velocity);
        _stop = canFling && speed.abs() > gesture.cancelVelocity
            ? sheet.next(position, speed)
            : sheet.nearest(position);
      }
      if (isAwayFromRest) animateToRest(axisVelocity);
      _fireDragEnd();
      _notifyDragEnded();
    }
  }

  /// Asks [onWillDismiss] whether a dismissal may go ahead.
  ///
  /// A synchronous answer is acted on at once, with the release [velocity].
  /// A pending one holds the page where it is, ignoring new drags, and the
  /// continuation resumes from rest. An answer that arrives after the
  /// question was abandoned (the page was reset or disposed, or its route was
  /// popped meanwhile) is dropped. When [onWillDismiss] throws, the page stays.
  void _confirmDismiss({
    required void Function(double velocity) onConfirmed,
    required void Function(double velocity) onDenied,
    double velocity = 0,
  }) {
    final callback = onWillDismiss;
    if (callback == null) {
      onConfirmed(velocity);
      return;
    }
    final FutureOr<bool> answer;
    try {
      answer = callback();
    } catch (_) {
      onDenied(velocity);
      rethrow;
    }
    if (answer is bool) {
      answer ? onConfirmed(velocity) : onDenied(velocity);
      return;
    }

    final id = ++_confirmation;
    _isConfirming = true;
    bool isCurrent() => !_isDisposed && id == _confirmation;
    unawaited(
      answer.then(
        (allowed) {
          if (!isCurrent()) return;
          _isConfirming = false;
          if (isRouteLeaving?.call() ?? false) return;
          allowed ? onConfirmed(0) : onDenied(0);
        },
        onError: (Object error, StackTrace stackTrace) {
          if (isCurrent()) {
            _isConfirming = false;
            onDenied(0);
          }
          Error.throwWithStackTrace(error, stackTrace);
        },
      ),
    );
  }

  /// Abandons any drag or rebound immediately and returns to the origin.
  void reset() {
    final wasDragging = _isDragging;
    _isDragging = false;
    _lockedAxis = null;
    _confirmation++;
    _isConfirming = false;
    _animationController.stop();
    _isExiting = false;
    _animationStartOffset = Offset.zero;
    _animationTargetOffset = Offset.zero;
    setOffset(restOffset);
    if (wasDragging) {
      _fireDragCancel();
      _notifyDragEnded();
    }
  }

  bool get _hasReachedDismissThreshold =>
      _isPastThresholdAlong(Axis.horizontal) ||
      _isPastThresholdAlong(Axis.vertical);

  bool _isPastThresholdAlong(Axis axis) {
    if (_layoutSize.isEmpty) return false;
    final sheet = _sheet;
    double ratio(double coordinate, double size) =>
        sheet == null ? coordinate.abs() / size : _sheetDismissRatio(sheet);
    if (sheet != null &&
        (!sheet.canDismiss || _sheetDismissRatio(sheet) <= 0)) {
      return false;
    }

    final horizontalSide =
        (_dragOffset.dx > 0) == (_textDirection == TextDirection.ltr)
            ? DismissiblePageSide.end
            : DismissiblePageSide.start;
    final verticalSide =
        _dragOffset.dy > 0 ? DismissiblePageSide.down : DismissiblePageSide.up;

    return switch (axis) {
      Axis.horizontal => isDeltaAllowed(Offset(_dragOffset.dx, 0)) &&
          _dragOffset.dx != 0 &&
          ratio(_dragOffset.dx, _layoutSize.width) >=
              (dismissThresholds[horizontalSide] ?? _kDismissThreshold),
      Axis.vertical => isDeltaAllowed(Offset(0, _dragOffset.dy)) &&
          _dragOffset.dy != 0 &&
          ratio(_dragOffset.dy, _layoutSize.height) >=
              (dismissThresholds[verticalSide] ?? _kDismissThreshold),
    };
  }

  bool get _isHorizontalAxis => switch (direction) {
        DismissiblePageDismissDirection.horizontal ||
        DismissiblePageDismissDirection.startToEnd ||
        DismissiblePageDismissDirection.endToStart =>
          true,
        DismissiblePageDismissDirection.all =>
          _dragOffset.dx.abs() > _dragOffset.dy.abs(),
        _ => false,
      };

  /// Reads a release as a deliberate outward fling, a retreat back towards the
  /// origin, or neither.
  ///
  /// The two are deliberately asymmetric: a retreat needs only a hint of
  /// speed, an outward fling needs a clearly fast one and some distance. When
  /// in doubt the page stays. So a retreat also counts along an axis that is
  /// past its threshold while the page moved further along the other one.
  _FlingDirection _flingDirection(Offset velocity) {
    final fling = _axisFling(velocity);
    if (fling == _FlingDirection.none &&
        (_isRetreating(Axis.horizontal, velocity.dx) ||
            _isRetreating(Axis.vertical, velocity.dy))) {
      return _FlingDirection.inward;
    }
    return fling;
  }

  bool _isRetreating(Axis axis, double velocity) {
    final coordinate =
        axis == Axis.horizontal ? _dragOffset.dx : _dragOffset.dy;
    return coordinate * velocity < 0 &&
        velocity.abs() > gesture.cancelVelocity &&
        _isPastThresholdAlong(axis);
  }

  _FlingDirection _axisFling(Offset pixelsPerSecond) {
    final isHorizontal = _isHorizontalAxis;
    final velocity = isHorizontal ? pixelsPerSecond.dx : pixelsPerSecond.dy;
    final coordinate = isHorizontal ? _dragOffset.dx : _dragOffset.dy;
    if (coordinate == 0) return _FlingDirection.none;

    final speed = velocity.abs();
    if (coordinate * velocity < 0) {
      return speed > gesture.cancelVelocity
          ? _FlingDirection.inward
          : _FlingDirection.none;
    }
    if (speed <= gesture.flingVelocity) return _FlingDirection.none;

    final extent = isHorizontal ? _layoutSize.width : _layoutSize.height;
    final sheet = _sheet;
    if (extent <= 0) return _FlingDirection.none;
    final moved =
        sheet == null ? coordinate.abs() / extent : _sheetDismissRatio(sheet);
    if (moved < gesture.flingMinDistance || (sheet != null && moved <= 0)) {
      return _FlingDirection.none;
    }
    return isDeltaAllowed(_velocityVector(velocity))
        ? _FlingDirection.outward
        : _FlingDirection.none;
  }

  void cancelDrag() {
    if (!_isDragging) return;
    _isDragging = false;
    _lockedAxis = null;
    // A pop cancels the pointers. Going back would then work against the
    // transition that takes the page away.
    if (isAwayFromRest && !(isRouteLeaving?.call() ?? false)) animateToRest();
    _afterBuild(_fireDragCancel);
    _notifyDragEnded();
  }

  /// Lets a new touch take hold of a page that has left the screen but was not
  /// removed. A finger that was already down when the page left cannot: its
  /// release would dismiss the page a second time.
  void handlePointerDown(int pointer) {
    _ignoredPointers = {..._ignoredPointers}..remove(pointer);
    if (_isExiting && !isAnimating) _isExiting = false;
  }

  /// Brings back a page that started to leave but was not removed.
  void comeBack() {
    if (!_isExiting) return;
    _isExiting = false;
    _animationController.stop();
    if (isAwayFromRest) animateToRest();
  }

  void animateToRest([double velocity = 0]) {
    _animateTo(restOffset, _velocityVector(velocity));
  }

  /// Dismisses the page without a drag: it winds up slightly against the
  /// exit direction, then accelerates off-screen while [onDismissed] runs. A
  /// sheet leaves without the wind-up.
  ///
  /// Leaves from [side], or from the side the configured direction dismisses
  /// towards. Does nothing while an exit is already running. A drag in progress
  /// is cancelled, so its release does not dismiss the page again. Once the
  /// page's route was popped there is nothing left to dismiss.
  void dismiss({DismissiblePageSide? side}) {
    if (_isExiting || _isConfirming) return;
    if (!(_sheet?.canDismiss ?? true)) return;
    if (isRouteLeaving?.call() ?? false) return;
    _dropDrag();
    _confirmDismiss(
      onConfirmed: (_) => _dismissNow(side),
      onDenied: (_) {
        if (isAwayFromRest) animateToRest();
      },
    );
  }

  void _dismissNow(DismissiblePageSide? side) {
    _isExiting = true;
    final exit = motion.exit;
    final isSheet = _sheet != null;
    exitDuration = exit is DismissiblePageCurveExit
        ? exit.duration
        : isSheet
            ? _kSheetExitDuration
            : _kDismissDuration;
    onDismissStart?.call();
    if (_layoutSize.isEmpty) {
      onDismissed();
      onExited?.call();
      return;
    }

    final width = _exitSize.width;
    final height = _exitSize.height;
    final isLtr = _textDirection == TextDirection.ltr;
    final sheet = _sheet;
    final target = sheet != null
        ? _sheetExit(sheet, _dragOffset)
        : switch (side ?? _defaultExitSide) {
            DismissiblePageSide.up => Offset(0, -height),
            DismissiblePageSide.down => Offset(0, height),
            DismissiblePageSide.start => Offset(isLtr ? -width : width, 0),
            DismissiblePageSide.end => Offset(isLtr ? width : -width, 0),
          };
    _animateTo(
      target,
      Offset.zero,
      duration: exitDuration,
      curve: exit is DismissiblePageCurveExit
          ? exit.curve
          : isSheet
              ? _kSheetExitCurve
              : _kExitCurve,
    );
    onDismissed();
  }

  DismissiblePageSide get _defaultExitSide => switch (direction) {
        DismissiblePageDismissDirection.up => DismissiblePageSide.up,
        DismissiblePageDismissDirection.horizontal ||
        DismissiblePageDismissDirection.startToEnd =>
          DismissiblePageSide.end,
        DismissiblePageDismissDirection.endToStart => DismissiblePageSide.start,
        _ => DismissiblePageSide.down,
      };

  // A sheet is at the edge, so it is off-screen once it moved by its own size.
  // The finger can already have taken it further.
  Offset _sheetExit(_SheetStops sheet, Offset from) =>
      sheet.toward * max(_sheetSize(sheet), sheet.along(from));

  Offset get _dragExitTarget {
    final sheet = _sheet;
    return sheet != null
        ? _sheetExit(sheet, _dragOffset)
        : _isHorizontalAxis
            ? Offset(_dragOffset.dx.sign * _exitSize.width, _dragOffset.dy)
            : Offset(_dragOffset.dx, _dragOffset.dy.sign * _exitSize.height);
  }

  /// How long the page takes to leave. Known when [onDismissStart] is called.
  Duration exitDuration = _kDismissDuration;

  // How a page that is released at [velocity] leaves.
  ({Duration duration, Curve curve}) _exitFor(double velocity) {
    // The finger already took it off-screen, so its route has nothing to wait
    // for.
    if (_dragExitTarget == _dragOffset) {
      return (duration: Duration.zero, curve: Curves.linear);
    }
    final exit = motion.exit;
    if (exit is DismissiblePageCurveExit) {
      return (duration: exit.duration, curve: exit.curve);
    }
    final speed = velocity.abs();
    if (speed < _kMomentumVelocity) {
      // Released slowly, so there is no momentum to carry. Easing out would
      // make the page lurch away from a standstill; it is pushed off with a
      // gentle acceleration instead.
      return (duration: _kSlowExitDuration, curve: Curves.easeIn);
    }
    // easeOutCubic starts at three times the average speed, so this makes the
    // page leave at the speed it was released at.
    final distance = (_dragExitTarget - _dragOffset).distance;
    final milliseconds = _kEaseOutCubicStartSlope * 1000 * distance / speed;
    return (
      duration: Duration(
        milliseconds: milliseconds
            .clamp(_kMomentumExitMinMs, _kMomentumExitMaxMs)
            .round(),
      ),
      curve: Curves.easeOutCubic,
    );
  }

  void animateOut(double velocity) {
    final (:duration, :curve) = _exitFor(velocity);
    _animateTo(
      _dragExitTarget,
      Offset.zero,
      duration: duration,
      curve: curve,
    );
  }

  Offset _velocityVector(double velocity) =>
      _isHorizontalAxis ? Offset(velocity, 0) : Offset(0, velocity);

  void _animateTo(
    Offset target,
    Offset velocity, {
    Duration? duration,
    Curve? curve,
  }) {
    final delta = target - _dragOffset;
    if (delta == Offset.zero) {
      setOffset(target);
      // The finger already took it off-screen.
      if (_isExiting) {
        _afterBuild(notifyListeners);
        onExited?.call();
      }
      return;
    }
    _animationStartOffset = _dragOffset;
    _animationTargetOffset = target;
    _animationController.value = 0;

    var rebound = motion.rebound;
    if (rebound is DismissiblePageSpringRebound &&
        target == Offset.zero &&
        !(_sheet?.canOvershoot ?? true)) {
      rebound = rebound._withoutOvershoot;
    }
    // Like the transition of a modal sheet, which must not end before this.
    final isReduced =
        _sheet != null && SemanticsBinding.instance.disableAnimations;
    if (isReduced) {
      _animationController.animateTo(
        1,
        duration: (duration ?? _transitionDuration) * _kReducedMotionFactor,
      );
    } else if (duration == null && rebound is DismissiblePageSpringRebound) {
      // The spring runs on the fraction of the way to the target, so the
      // velocity is projected onto the line between start and target.
      final fractionVelocity = min(
        (velocity.dx * delta.dx + velocity.dy * delta.dy) /
            delta.distanceSquared,
        rebound._maxFractionVelocity,
      );
      _animationController.animateWith(
        SpringSimulation(
          rebound._spring,
          0,
          1,
          fractionVelocity,
          tolerance: Tolerance(
            distance: _kSpringDistanceTolerance / delta.distance,
            velocity: _kSpringVelocityTolerance / delta.distance,
          ),
        ),
      );
    } else {
      _animationController.animateTo(
        1,
        duration: duration ??
            (rebound is DismissiblePageCurveRebound
                ? rebound.duration
                : _kDismissDuration),
        curve: curve ??
            (rebound is DismissiblePageCurveRebound
                ? rebound.curve
                : Curves.linear),
      );
    }
  }

  void _handleAnimationTick() {
    setOffset(
      Offset.lerp(
        _animationStartOffset,
        _animationTargetOffset,
        _animationController.value,
      )!,
    );
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      setOffset(_animationTargetOffset);
      _animationStartOffset = _animationTargetOffset;
      if (_isExiting) onExited?.call();
    }
  }

  void _tickThresholdHaptics() {
    if (!_isDragging || !motion.thresholdHaptics) return;
    final isPast = _hasReachedDismissThreshold;
    if (isPast == _isPastThreshold) return;
    _isPastThreshold = isPast;
    unawaited(HapticFeedback.lightImpact());
  }

  @override
  void dispose() {
    _isDisposed = true;
    _animationController.dispose();
    super.dispose();
  }
}
