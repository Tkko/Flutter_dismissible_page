part of 'dismissible_page.dart';

// Every tuning constant of the library lives here, so the feel of a dismissal
// can be read and adjusted in one place.
//
// The defaults of public parameters (for example the fields of
// `DismissiblePageMotion` or `DismissiblePageGesture`) stay inline in their
// signatures instead,
// so that the generated documentation shows their values.

/// The fraction of the page a drag must cover to dismiss it, for sides that
/// have no entry in `dismissThresholds`.
const double _kDismissThreshold = 0.18;

/// How far from its edge, in logical pixels, a scrollable still counts as
/// resting at that edge, so a bounce that has not quite settled does not stop
/// a pull from dismissing the page.
const double _kEdgeTolerance = 2;

/// Winds up by about 1.5% of the travel, then accelerates away. Unlike
/// [Curves.easeInBack], whose wind-up is roughly 10%, it reads as a nudge
/// instead of a bounce.
const Curve _kExitCurve = Cubic(0.55, -0.12, 0.85, 0.45);

/// How long [DismissiblePage.dismiss] takes to leave, unless the motion's exit
/// sets its own duration.
const Duration _kDismissDuration = Duration(milliseconds: 340);

/// Release speed, in page pixels per second, from which a page leaving the
/// screen keeps its momentum instead of accelerating away from rest.
const double _kMomentumVelocity = 400;

/// How a sheet opens and closes by itself, also when it is dismissed without a
/// drag: without a wind-up. A sheet as tall as the screen covers a lot of it in
/// one frame, so the curve is flatter at its start than [Curves.easeOutCubic].
const Duration _kSheetEnterDuration = Duration(milliseconds: 300);
const Duration _kSheetExitDuration = Duration(milliseconds: 250);
const Curve _kSheetCurve = Cubic(0.3, 0.6, 0.3, 1);

/// How long after a sheet starts to open a tap on its barrier does nothing.
const Duration _kDoubleTapGuard = Duration(milliseconds: 250);

const Duration _kSlowExitDuration = Duration(milliseconds: 280);

/// The shortest and longest a page leaving with momentum takes, in
/// milliseconds. A faster release leaves sooner, within these bounds.
const double _kMomentumExitMinMs = 140;
const double _kMomentumExitMaxMs = 260;

/// How fast `Curves.easeOutCubic` starts, as a multiple of its average speed.
/// Used to make a page leave at the speed it was released at.
const double _kEaseOutCubicStartSlope = 3;

/// A spring is done once its remaining motion is below this many pixels...
const double _kSpringDistanceTolerance = 0.25;

/// ...and this many pixels per second, so it settles without a visible tail.
const double _kSpringVelocityTolerance = 5;

const Duration _transitionDuration = Duration(milliseconds: 250);

const Radius _kSheetRadius = Radius.circular(28);

/// The least that counts as the size of what a full page covers at the edge of
/// the screen, such as the status bar.
const double _kFullPageDistance = 48;

/// How many times that size before a full page a sheet starts to become one. At
/// 1, its content would stop below the status bar while the sheet still grows.
const double _kFullPageFactor = 4;

/// The farthest a sheet moves past its ends, in logical pixels...
const double _kStretchLimit = 90;

/// ...and how much of the finger's movement it follows at first.
const double _kStretchStiffness = 0.55;

/// How much smaller the page behind a sheet gets, and its corners then.
const double _kBackgroundScale = 0.08;
const double _kBackgroundRadius = 12;

/// How much narrower Android's back gesture makes a sheet, in logical pixels,
/// and how it follows the finger. The values of Android's own sheets.
const double _kBackGestureShrink = 48;
const Curve _kBackGestureCurve = Cubic(0.1, 0.1, 0, 1);

/// How much is left of the duration of an animation when the device asks to
/// disable them, as in [AnimationController].
const double _kReducedMotionFactor = 0.05;

/// The same value as Material's `Colors.black54`.
const Color _kSheetBarrierColor = Color(0x8A000000);

/// Where lists in a page use its controller by themselves, as Flutter does it.
const Set<TargetPlatform> _kMobilePlatforms = {
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.fuchsia,
};

/// Where lists in a sheet do. Flutter leaves out desktops, where a list would
/// then not move the sheet.
final Set<TargetPlatform> _kAllPlatforms = TargetPlatform.values.toSet();

/// Fully transparent, the same value as Material's `Colors.transparent`.
const Color _kTransparent = Color(0x00000000);
