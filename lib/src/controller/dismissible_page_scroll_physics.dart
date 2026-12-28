part of '../dismissible_page.dart';

/// See [DismissiblePageScrollMotion.fling].
///
/// Not a [BouncingScrollPhysics], which holds back the first pixels of a drag.
class _FlingScrollPhysics extends ScrollPhysics {
  const _FlingScrollPhysics(this.motion, {super.parent});

  static const _bouncing = BouncingScrollPhysics();

  final DismissiblePageFlingScroll motion;

  @override
  _FlingScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      _FlingScrollPhysics(motion, parent: buildParent(ancestor));

  // Just above critical damping. Wheels ask where a fling ends at an infinite
  // time, for which Flutter's critically damped spring has no number.
  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(
        mass: 0.5,
        stiffness: motion.bounceStiffness,
        ratio: 1.01,
      );

  @override
  double carriedMomentum(double existingVelocity) =>
      _bouncing.carriedMomentum(existingVelocity);

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) =>
      _bouncing.applyPhysicsToUserOffset(position, offset);

  // A list with a controller of its own doesn't wait for the page, so it would
  // move past its edge together with it. It keeps the edges of the platform.
  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) =>
      position is _DismissiblePageScrollPosition
          ? 0
          : super.applyBoundaryConditions(position, value);

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final tolerance = toleranceFor(position);
    if (position.outOfRange) {
      return BouncingScrollSimulation(
        position: position.pixels,
        velocity: velocity,
        leadingExtent: position.minScrollExtent,
        trailingExtent: position.maxScrollExtent,
        spring: spring,
        tolerance: tolerance,
      );
    }
    if (velocity.abs() < tolerance.velocity) return null;
    final edge =
        velocity > 0 ? position.maxScrollExtent : position.minScrollExtent;
    // At an edge that doesn't bounce the drag ends at once, and its speed is for
    // the page.
    if (position.pixels == edge &&
        applyBoundaryConditions(position, edge + velocity.sign) != 0) {
      return null;
    }
    return _FlingSimulation(
      position: position.pixels,
      velocity: velocity,
      friction: motion.friction,
      edge: edge,
      spring: spring,
      tolerance: tolerance,
    );
  }
}

/// A fling that hands its speed to a spring when it gets to [edge].
class _FlingSimulation extends Simulation {
  _FlingSimulation({
    required double position,
    required double velocity,
    required double friction,
    required double edge,
    required SpringDescription spring,
    required super.tolerance,
  }) : _fling = ClampingScrollSimulation(
          position: position,
          velocity: velocity,
          friction: friction,
          tolerance: tolerance,
        ) {
    bool isPast(double time) =>
        velocity > 0 ? _fling.x(time) >= edge : _fling.x(time) <= edge;
    if (!isPast(double.infinity)) return;
    // Longer than most flings take.
    var after = 20.0;
    while (!isPast(after)) {
      after *= 2;
    }
    var before = 0.0;
    for (var i = 0; i < 30; i++) {
      final middle = (before + after) / 2;
      isPast(middle) ? after = middle : before = middle;
    }
    _edgeTime = after;
    _bounce = ScrollSpringSimulation(
      spring,
      edge,
      edge,
      _fling.dx(after).clamp(-_maxBounceVelocity, _maxBounceVelocity),
      tolerance: tolerance,
    );
  }

  static const _maxBounceVelocity = 5000.0;

  final ClampingScrollSimulation _fling;
  double _edgeTime = double.infinity;

  // Null for a fling that stops before the edge.
  Simulation? _bounce;

  // Wheels ask for an infinite time, which no edge time is after.
  bool _isFlinging(double time) => _bounce == null || time < _edgeTime;

  @override
  double x(double time) =>
      _isFlinging(time) ? _fling.x(time) : _bounce!.x(time - _edgeTime);

  @override
  double dx(double time) =>
      _isFlinging(time) ? _fling.dx(time) : _bounce!.dx(time - _edgeTime);

  @override
  bool isDone(double time) => _isFlinging(time)
      ? _fling.isDone(time)
      : _bounce!.isDone(time - _edgeTime);
}
