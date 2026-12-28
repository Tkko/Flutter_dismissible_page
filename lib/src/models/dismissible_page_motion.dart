part of '../dismissible_page.dart';

/// How the page returns to its origin when a drag ends without dismissing.
@immutable
sealed class DismissiblePageRebound {
  const DismissiblePageRebound();

  /// A time-based rebound that ignores release velocity and runs for
  /// [DismissiblePageCurveRebound.duration] along
  /// [DismissiblePageCurveRebound.curve].
  const factory DismissiblePageRebound.curve({
    Curve curve,
    Duration duration,
  }) = DismissiblePageCurveRebound;

  /// A physics-based rebound that starts from the release velocity.
  ///
  /// A damping ratio of 1 or more settles without overshoot, however fast the
  /// release. Lower values overshoot the origin and oscillate before settling.
  const factory DismissiblePageRebound.spring({
    double stiffness,
    double dampingRatio,
  }) = DismissiblePageSpringRebound;

  /// A spring that overshoots the origin slightly before settling.
  const factory DismissiblePageRebound.bouncy() =
      DismissiblePageSpringRebound.bouncy;
}

/// A [DismissiblePageRebound] that eases back along a [curve].
final class DismissiblePageCurveRebound extends DismissiblePageRebound {
  /// Creates a time-based rebound.
  const DismissiblePageCurveRebound({
    this.curve = Curves.easeOutCubic,
    this.duration = const Duration(milliseconds: 200),
  });

  /// The easing curve of the rebound.
  final Curve curve;

  /// How long the rebound takes.
  final Duration duration;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DismissiblePageCurveRebound &&
          curve == other.curve &&
          duration == other.duration;

  @override
  int get hashCode => Object.hash(curve, duration);
}

/// A [DismissiblePageRebound] driven by a spring simulation.
final class DismissiblePageSpringRebound extends DismissiblePageRebound {
  /// Creates a spring rebound.
  const DismissiblePageSpringRebound({
    this.stiffness = 900,
    this.dampingRatio = 1.0,
  })  : assert(stiffness > 0, 'stiffness must be greater than 0'),
        assert(dampingRatio > 0, 'dampingRatio must be greater than 0');

  /// A spring that overshoots the origin slightly before settling.
  const DismissiblePageSpringRebound.bouncy() : this(dampingRatio: 0.65);

  DismissiblePageSpringRebound get _withoutOvershoot => dampingRatio >= 1
      ? this
      : DismissiblePageSpringRebound(stiffness: stiffness);

  /// Spring stiffness, for a mass of 1.
  final double stiffness;

  /// Spring damping relative to critical damping.
  final double dampingRatio;

  SpringDescription get _spring => SpringDescription.withDampingRatio(
        mass: 1,
        stiffness: stiffness,
        ratio: dampingRatio,
      );

  // How fast the spring may start, in distances to the origin per second. A
  // damped spring overshoots as well when it is pushed harder than this.
  double get _maxFractionVelocity => dampingRatio < 1
      ? double.infinity
      : sqrt(stiffness) *
          (dampingRatio + sqrt(dampingRatio * dampingRatio - 1));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DismissiblePageSpringRebound &&
          stiffness == other.stiffness &&
          dampingRatio == other.dampingRatio;

  @override
  int get hashCode => Object.hash(stiffness, dampingRatio);
}

/// How the page leaves the screen when it is dismissed.
///
/// It applies when the page slides away itself, that is when
/// [DismissiblePageMotion.continueOnDismiss] is on, and to
/// [DismissiblePage.dismiss].
@immutable
sealed class DismissiblePageExit {
  const DismissiblePageExit();

  /// Carries the release velocity: a fast release keeps its speed and eases
  /// out, a slow one accelerates away from rest. [DismissiblePage.dismiss],
  /// which has no velocity, winds up slightly and then accelerates away.
  const factory DismissiblePageExit.momentum() = DismissiblePageMomentumExit;

  /// Always leaves along [curve] over [duration], whatever the release speed.
  ///
  /// A curve that dips below zero at first, such as [Curves.easeInBack],
  /// winds up against the exit direction before leaving.
  const factory DismissiblePageExit.curve(
    Curve curve, {
    Duration duration,
  }) = DismissiblePageCurveExit;
}

/// A [DismissiblePageExit] that carries the release velocity.
final class DismissiblePageMomentumExit extends DismissiblePageExit {
  /// Creates a momentum exit.
  const DismissiblePageMomentumExit();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is DismissiblePageMomentumExit;

  @override
  int get hashCode => (DismissiblePageMomentumExit).hashCode;
}

/// A [DismissiblePageExit] along a fixed curve and duration.
final class DismissiblePageCurveExit extends DismissiblePageExit {
  /// Creates an exit along [curve] over [duration].
  const DismissiblePageCurveExit(
    this.curve, {
    this.duration = const Duration(milliseconds: 300),
  });

  /// The exit curve.
  final Curve curve;

  /// How long the exit takes.
  final Duration duration;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DismissiblePageCurveExit &&
          curve == other.curve &&
          duration == other.duration;

  @override
  int get hashCode => Object.hash(curve, duration);
}

/// How lists in a page or a sheet move when they are flung.
///
/// A list with [ScrollPhysics] of its own that decide this, such as
/// [ClampingScrollPhysics], keeps them.
@immutable
sealed class DismissiblePageScrollMotion {
  const DismissiblePageScrollMotion();

  /// Feels at home on every platform: [DismissiblePageScrollMotion.platform] on
  /// iOS and macOS, where lists fling far and bounce already, and
  /// [DismissiblePageScrollMotion.fling] on the others.
  const factory DismissiblePageScrollMotion.adaptive() =
      DismissiblePageAdaptiveScroll;

  /// A fling goes far and then stops, and bounces at the edges, on every
  /// platform. iOS slows down early and creeps on for seconds instead, and
  /// Android doesn't bounce.
  ///
  /// A list only bounces with the controller of the page, which most lists get
  /// by themselves. With another one it keeps the edges of the platform.
  const factory DismissiblePageScrollMotion.fling({
    double friction,
    double bounceStiffness,
  }) = DismissiblePageFlingScroll;

  /// Lists scroll as in the rest of the app.
  const factory DismissiblePageScrollMotion.platform() =
      DismissiblePagePlatformScroll;
}

/// A [DismissiblePageScrollMotion] that depends on the platform.
final class DismissiblePageAdaptiveScroll extends DismissiblePageScrollMotion {
  /// Creates a scroll motion that suits the platform.
  const DismissiblePageAdaptiveScroll();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is DismissiblePageAdaptiveScroll;

  @override
  int get hashCode => (DismissiblePageAdaptiveScroll).hashCode;
}

/// A [DismissiblePageScrollMotion] that is the same on every platform.
final class DismissiblePageFlingScroll extends DismissiblePageScrollMotion {
  /// Creates a scroll motion with flings that go far.
  const DismissiblePageFlingScroll({
    this.friction = 0.011,
    this.bounceStiffness = 200,
  })  : assert(friction > 0, 'friction must be greater than 0'),
        assert(bounceStiffness > 0, 'bounceStiffness must be greater than 0');

  /// What slows a fling down. With less of it, a fling goes further. Lists on
  /// Android have 0.015.
  final double friction;

  /// How stiff the spring at the edges is, for a mass of 0.5. Lists on iOS have
  /// 100 in Flutter.
  final double bounceStiffness;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DismissiblePageFlingScroll &&
          friction == other.friction &&
          bounceStiffness == other.bounceStiffness;

  @override
  int get hashCode => Object.hash(friction, bounceStiffness);
}

/// A [DismissiblePageScrollMotion] that leaves lists as they are.
final class DismissiblePagePlatformScroll extends DismissiblePageScrollMotion {
  /// Creates a scroll motion that changes nothing.
  const DismissiblePagePlatformScroll();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is DismissiblePagePlatformScroll;

  @override
  int get hashCode => (DismissiblePagePlatformScroll).hashCode;
}

/// Tunes how [DismissiblePage] and the lists in it move after a drag.
///
/// What counts as a dismissal (thresholds, fling speeds) is configured by
/// [DismissiblePageGesture].
@immutable
final class DismissiblePageMotion {
  ///
  const DismissiblePageMotion({
    this.rebound = const DismissiblePageRebound.spring(),
    this.exit = const DismissiblePageExit.momentum(),
    this.scroll = const DismissiblePageScrollMotion.adaptive(),
    this.continueOnDismiss = false,
    this.thresholdHaptics = false,
  });

  /// The defaults of a sheet. It moves further than a page that springs back,
  /// so its spring is softer: it keeps the speed of a flick, and swings a little
  /// past a snap point before it settles. It stops exactly at its largest size.
  ///
  /// Use this to change some values of a sheet and keep the others.
  const DismissiblePageMotion.sheet({
    this.rebound = const DismissiblePageRebound.spring(
      stiffness: 400,
      dampingRatio: 0.8,
    ),
    this.exit = const DismissiblePageExit.momentum(),
    this.scroll = const DismissiblePageScrollMotion.adaptive(),
    this.thresholdHaptics = false,
  }) : continueOnDismiss = true;

  /// How the page returns to its origin when a drag ends without dismissing.
  final DismissiblePageRebound rebound;

  /// How the page leaves the screen when it is dismissed.
  final DismissiblePageExit exit;

  /// How lists in the page move when they are flung.
  final DismissiblePageScrollMotion scroll;

  /// Whether the page keeps moving off-screen in the drag direction, carrying
  /// the release velocity, while [DismissiblePage.onDismissed] runs.
  ///
  /// The page stays off-screen afterwards, so [DismissiblePage.onDismissed]
  /// is expected to remove it.
  final bool continueOnDismiss;

  /// Whether a light impact haptic fires each time a drag crosses the dismiss
  /// threshold in either direction.
  ///
  /// On Android, declare `android.permission.VIBRATE` in the app's
  /// `AndroidManifest.xml`, otherwise the haptic may not play on some devices.
  /// iOS needs no configuration.
  final bool thresholdHaptics;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DismissiblePageMotion &&
          rebound == other.rebound &&
          exit == other.exit &&
          scroll == other.scroll &&
          continueOnDismiss == other.continueOnDismiss &&
          thresholdHaptics == other.thresholdHaptics;

  @override
  int get hashCode => Object.hash(
        rebound,
        exit,
        scroll,
        continueOnDismiss,
        thresholdHaptics,
      );
}
