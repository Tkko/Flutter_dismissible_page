import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Bounces at the edges like iOS, but a fling goes further and then stops,
/// where iOS slows down early and creeps on for seconds.
class LivelyScrollPhysics extends BouncingScrollPhysics {
  const LivelyScrollPhysics({super.parent});

  // Android's lists have 0.015.
  static const _friction = 0.011;

  @override
  LivelyScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      LivelyScrollPhysics(parent: buildParent(ancestor));

  @override
  double get minFlingVelocity => kMinFlingVelocity;

  // Twice as stiff as the usual one.
  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(
        mass: 0.5,
        stiffness: 200,
      );

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange ||
        velocity.abs() < toleranceFor(position).velocity) {
      return super.createBallisticSimulation(position, velocity);
    }
    return _FlingSimulation(
      position: position.pixels,
      velocity: velocity,
      edge: velocity > 0 ? position.maxScrollExtent : position.minScrollExtent,
      spring: spring,
      tolerance: toleranceFor(position),
    );
  }
}

/// A fling that hands its speed to a spring when it gets to [edge].
class _FlingSimulation extends Simulation {
  _FlingSimulation({
    required double position,
    required double velocity,
    required double edge,
    required SpringDescription spring,
    required super.tolerance,
  }) : _fling = ClampingScrollSimulation(
          position: position,
          velocity: velocity,
          friction: LivelyScrollPhysics._friction,
          tolerance: tolerance,
        ) {
    bool isPast(double time) =>
        velocity > 0 ? _fling.x(time) >= edge : _fling.x(time) <= edge;
    // Longer than any fling takes.
    var after = 20.0;
    if (!isPast(after)) return;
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
  Simulation? _bounce;

  @override
  double x(double time) =>
      time < _edgeTime ? _fling.x(time) : _bounce!.x(time - _edgeTime);

  @override
  double dx(double time) =>
      time < _edgeTime ? _fling.dx(time) : _bounce!.dx(time - _edgeTime);

  @override
  bool isDone(double time) => time < _edgeTime
      ? _fling.isDone(time)
      : _bounce!.isDone(time - _edgeTime);
}
