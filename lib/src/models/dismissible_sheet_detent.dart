part of '../dismissible_page.dart';

/// A size at which a sheet can rest.
///
/// It is the height of a bottom or top sheet, and the width of a side sheet. A
/// detent that is larger than the space for the sheet is limited to it. Only
/// [DismissibleSheetDetent.fullPage] also covers the status bar. To keep a
/// footer visible at every detent, see [DismissibleSheetVisibleArea].
@immutable
abstract final class DismissibleSheetDetent {
  const DismissibleSheetDetent();

  /// Rests with `pixels` logical pixels of the sheet visible.
  const factory DismissibleSheetDetent.pixels(double pixels) =
      DismissibleSheetPixelsDetent;

  /// Rests at a fraction of the whole space, from 0.0 to 1.0.
  ///
  /// That is the height of the screen for a modal bottom sheet, with the status
  /// bar, and the width for a side sheet.
  const factory DismissibleSheetDetent.fraction(double fraction) =
      DismissibleSheetFractionDetent;

  /// Rests as a page that covers all of the space, also the status bar.
  ///
  /// On the way there the sheet loses its corners, and one that is limited by
  /// its `maxWidth` gets as wide as the space. The height of the status bar is
  /// added to [MediaQueryData.padding] little by little, so an app bar or a
  /// [SafeArea] in it stays clear of it. A `margin` stays around the page.
  const factory DismissibleSheetDetent.fullPage() =
      DismissibleSheetFullPageDetent;

  double _resolve(double space);
}

/// A [DismissibleSheetDetent] in logical pixels.
final class DismissibleSheetPixelsDetent extends DismissibleSheetDetent {
  /// Creates a detent of a fixed size.
  const DismissibleSheetPixelsDetent(this.pixels)
      : assert(pixels > 0, 'pixels must be greater than 0');

  /// How much of the sheet is visible.
  final double pixels;

  @override
  double _resolve(double space) => pixels;

  @override
  bool operator ==(Object other) =>
      other is DismissibleSheetPixelsDetent && pixels == other.pixels;

  @override
  int get hashCode => Object.hash(DismissibleSheetPixelsDetent, pixels);
}

/// A [DismissibleSheetDetent] relative to the space for the sheet.
final class DismissibleSheetFractionDetent extends DismissibleSheetDetent {
  /// Creates a detent of a relative size.
  const DismissibleSheetFractionDetent(this.fraction)
      : assert(
          fraction > 0 && fraction <= 1,
          'fraction must be greater than 0.0 and at most 1.0',
        );

  /// The visible part, as a fraction of the space.
  final double fraction;

  @override
  double _resolve(double space) => space * fraction;

  @override
  bool operator ==(Object other) =>
      other is DismissibleSheetFractionDetent && fraction == other.fraction;

  @override
  int get hashCode => Object.hash(DismissibleSheetFractionDetent, fraction);
}

/// A [DismissibleSheetDetent] that covers all of the space.
final class DismissibleSheetFullPageDetent extends DismissibleSheetDetent {
  /// Creates a detent that turns the sheet into a page.
  const DismissibleSheetFullPageDetent();

  @override
  double _resolve(double space) => double.infinity;

  @override
  bool operator ==(Object other) => other is DismissibleSheetFullPageDetent;

  @override
  int get hashCode => (DismissibleSheetFullPageDetent).hashCode;
}

/// One place where a sheet rests: how far it is moved from fully open.
typedef _SheetStop = ({double offset, DismissibleSheetDetent? detent});

/// Where a sheet rests, and how it moves between and past those places.
///
/// A page has none of this. It rests at its origin only.
@immutable
class _SheetStops {
  const _SheetStops({
    required this.toward,
    required this.space,
    required this.extent,
    required this.stops,
    required this.canDismiss,
    required this.canStretch,
    required this.canOvershoot,
    this.inset = 0,
  });

  /// The direction in which the sheet leaves, as a unit vector on the screen.
  final Offset toward;

  /// How much room there is up to the edge that the sheet is at. It changes when
  /// that edge moves, as with the keyboard, and not with the detents.
  final double space;

  /// How large the sheet is when it is fully open, with its margin at the edge.
  /// Only known with detents.
  final double extent;

  /// Sorted from fully open, which has an offset of 0, to the smallest one.
  final List<_SheetStop> stops;

  /// Whether the sheet can leave. If not, it resists below its smallest stop.
  final bool canDismiss;

  /// Whether the sheet can be pulled a little past fully open.
  final bool canStretch;

  /// Whether a spring may take it past fully open.
  final bool canOvershoot;

  /// How much narrower than its layout the sheet is on its left and right, until
  /// it gets from [nextOffset] to a full page.
  final double inset;

  double get lowest => stops.last.offset;

  /// The offset of the largest stop that is not fully open, or infinity.
  double get nextOffset {
    for (final stop in stops) {
      if (stop.offset > 0) return stop.offset;
    }
    return double.infinity;
  }

  /// The [inset] of a sheet that is moved to [position].
  double insetAt(double position) =>
      inset * (position / nextOffset).clamp(0.0, 1.0);

  double along(Offset offset) => offset.dx * toward.dx + offset.dy * toward.dy;

  int nearest(double position) {
    var best = 0;
    for (var i = 1; i < stops.length; i++) {
      if ((stops[i].offset - position).abs() <
          (stops[best].offset - position).abs()) {
        best = i;
      }
    }
    return best;
  }

  /// The next stop from [position] in the direction of [velocity], or the last
  /// one there is.
  int next(double position, double velocity) {
    if (velocity < 0) {
      final index = stops.lastIndexWhere((stop) => stop.offset < position - 1);
      return max(index, 0);
    }
    final index = stops.indexWhere((stop) => stop.offset > position + 1);
    return index < 0 ? stops.length - 1 : index;
  }

  /// Where the sheet goes when the finger moves it by [delta].
  double drag(double position, double delta) {
    // Past its ends the sheet moves less and less. The finger's own way there
    // is worked out first, so that coming back takes as long.
    var finger = position;
    if (canStretch && position < 0) {
      finger = -_unresisted(-position);
    } else if (!canDismiss && position > lowest) {
      finger = lowest + _unresisted(position - lowest);
    }
    finger += delta;
    if (finger < 0) {
      // A spring can overshoot the origin. From there it only moves back.
      return canStretch ? -_resisted(-finger) : max(finger, min(position, 0));
    }
    return !canDismiss && finger > lowest
        ? lowest + _resisted(finger - lowest)
        : finger;
  }

  static double _resisted(double distance) =>
      _kStretchLimit *
      (1 - 1 / (distance * _kStretchStiffness / _kStretchLimit + 1));

  static double _unresisted(double distance) =>
      _kStretchLimit /
      _kStretchStiffness *
      (1 / (1 - min(distance / _kStretchLimit, 0.99)) - 1);

  @override
  bool operator ==(Object other) =>
      other is _SheetStops &&
      toward == other.toward &&
      space == other.space &&
      extent == other.extent &&
      canDismiss == other.canDismiss &&
      canStretch == other.canStretch &&
      canOvershoot == other.canOvershoot &&
      inset == other.inset &&
      listEquals(stops, other.stops);

  @override
  int get hashCode => Object.hash(
        toward,
        space,
        extent,
        canDismiss,
        canStretch,
        canOvershoot,
        inset,
        Object.hashAll(stops),
      );
}
