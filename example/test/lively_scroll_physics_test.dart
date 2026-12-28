import 'package:dismissible_page_example/demo/theme/lively_scroll_physics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  FixedScrollMetrics at(double pixels) => FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: 10000,
        pixels: pixels,
        viewportDimension: 600,
        axisDirection: AxisDirection.down,
        devicePixelRatio: 3,
      );

  ({double farthest, double end, double time}) fling(
    ScrollPhysics physics,
    double from,
    double velocity,
  ) {
    final simulation = physics.createBallisticSimulation(at(from), velocity)!;
    var time = 0.0;
    var last = simulation.x(0);
    var farthest = last;
    while (!simulation.isDone(time) && time < 10) {
      time += 0.001;
      final x = simulation.x(time);
      expect((x - last).abs(), lessThan(velocity.abs() * 0.0015 + 0.1));
      last = x;
      if ((x - from).abs() > (farthest - from).abs()) farthest = x;
    }
    return (farthest: farthest, end: last, time: time);
  }

  test('a fling goes further than on iOS and Android, and ends sooner', () {
    for (final velocity in [2500.0, 5000.0]) {
      final lively = fling(const LivelyScrollPhysics(), 0, velocity);
      final ios = fling(const BouncingScrollPhysics(), 0, velocity);
      final android = fling(const ClampingScrollPhysics(), 0, velocity);
      printOnFailure('$velocity: $lively, iOS $ios, Android $android');
      expect(lively.end, greaterThan(android.end));
      expect(lively.time, lessThan(ios.time));
    }
  });

  test('a fling bounces at both edges', () {
    final down = fling(const LivelyScrollPhysics(), 9800, 4000);
    expect(down.farthest, greaterThan(10020));
    expect(down.end, closeTo(10000, 0.5));
    final up = fling(const LivelyScrollPhysics(), 200, -4000);
    expect(up.farthest, lessThan(-20));
    expect(up.end, closeTo(0, 0.5));
  });
}
