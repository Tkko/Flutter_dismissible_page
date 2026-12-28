part of '../dismissible_page.dart';

/// How large a sheet gets, and how it and the page behind it look.
///
/// Make one and use it for all sheets of an app, whether they are opened with
/// [DismissibleContextExt.showDismissibleSheet], given to a [Navigator] as a
/// [DismissibleSheetPage], or a part of a page as a [DismissibleSheet].
@immutable
final class DismissibleSheetStyle {
  /// Creates a style. The defaults are those of a sheet without one.
  const DismissibleSheetStyle({
    this.maxExtentFactor = 0.9,
    this.maxWidth = 640,
    this.borderRadius,
    this.margin = EdgeInsets.zero,
    this.enableStretch = true,
    this.edgeColor,
    this.barrierColor = _kSheetBarrierColor,
    this.barrierBlur = 0,
    this.barrierLabel,
    this.scaleBackground = false,
  })  : assert(
          maxExtentFactor > 0 && maxExtentFactor <= 1,
          'maxExtentFactor must be greater than 0.0 and at most 1.0',
        ),
        assert(maxWidth > 0, 'maxWidth must be greater than 0'),
        assert(barrierBlur >= 0, 'barrierBlur must not be negative');

  /// The largest the sheet can get without detents, as a fraction of the
  /// height of its navigator, or of the width for a side sheet. It never covers
  /// the status bar.
  final double maxExtentFactor;

  /// The widest the sheet can get, without its [margin]. A bottom or top sheet
  /// is centered on a wider screen. A side sheet with detents ignores it, and
  /// so does [DismissibleSheetDetent.fullPage].
  final double maxWidth;

  /// The corners the sheet is clipped to, or null for round corners on the
  /// side that faces the screen. [DismissibleSheetDetent.fullPage] has none.
  ///
  /// The clip also cuts off a shadow of the content. [BorderRadius.zero] does
  /// not clip, so that a `Material` with a shape and an elevation of its own
  /// can cast one.
  final BorderRadiusGeometry? borderRadius;

  /// The space around the sheet, for a floating look. The bottom margin stays
  /// above the keyboard.
  final EdgeInsetsGeometry margin;

  /// Whether the sheet follows a drag a little past its largest size, and gets
  /// larger with it. A sheet with [DismissibleSheetDetent.fullPage] does not.
  ///
  /// Set the [edgeColor] too, or paint all of the height that the content then
  /// gets. Otherwise the page behind shows below it.
  final bool enableStretch;

  /// The color that continues the sheet past its content at the edge of the
  /// screen, or null for none. Use the color of the content's surface.
  ///
  /// It is behind the keyboard, which has round corners on iOS, and in the gap
  /// that content without a flexible height leaves while the sheet is pulled
  /// past its largest size. A sheet with a [margin] at that edge has neither.
  final Color? edgeColor;

  /// The color behind the sheet. It fades as the sheet is dragged away.
  final Color barrierColor;

  /// How strongly the page behind the sheet is blurred, as the sigma of
  /// [ImageFilter.blur]. It fades with the [barrierColor].
  ///
  /// Zero, the default, blurs nothing. A blur covers the whole screen, which is
  /// slow on weak devices.
  final double barrierBlur;

  /// What screen readers call the barrier, such as
  /// `MaterialLocalizations.of(context).modalBarrierDismissLabel`. Without it,
  /// they can't tap the barrier to close the sheet.
  final String? barrierLabel;

  /// Whether the page behind a bottom sheet gets smaller while the sheet is
  /// fully open, like on iOS.
  ///
  /// Flutter leaves this out when the page behind is a route with a result type
  /// of its own, such as `MaterialPageRoute<String>`.
  final bool scaleBackground;

  /// A copy with some values changed, such as for one sheet of an app.
  ///
  /// Null keeps a value, so this can't take away a [borderRadius], an
  /// [edgeColor] or a [barrierLabel]. Create a new style for that.
  DismissibleSheetStyle copyWith({
    double? maxExtentFactor,
    double? maxWidth,
    BorderRadiusGeometry? borderRadius,
    EdgeInsetsGeometry? margin,
    bool? enableStretch,
    Color? edgeColor,
    Color? barrierColor,
    double? barrierBlur,
    String? barrierLabel,
    bool? scaleBackground,
  }) =>
      DismissibleSheetStyle(
        maxExtentFactor: maxExtentFactor ?? this.maxExtentFactor,
        maxWidth: maxWidth ?? this.maxWidth,
        borderRadius: borderRadius ?? this.borderRadius,
        margin: margin ?? this.margin,
        enableStretch: enableStretch ?? this.enableStretch,
        edgeColor: edgeColor ?? this.edgeColor,
        barrierColor: barrierColor ?? this.barrierColor,
        barrierBlur: barrierBlur ?? this.barrierBlur,
        barrierLabel: barrierLabel ?? this.barrierLabel,
        scaleBackground: scaleBackground ?? this.scaleBackground,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DismissibleSheetStyle &&
          maxExtentFactor == other.maxExtentFactor &&
          maxWidth == other.maxWidth &&
          borderRadius == other.borderRadius &&
          margin == other.margin &&
          enableStretch == other.enableStretch &&
          edgeColor == other.edgeColor &&
          barrierColor == other.barrierColor &&
          barrierBlur == other.barrierBlur &&
          barrierLabel == other.barrierLabel &&
          scaleBackground == other.scaleBackground;

  @override
  int get hashCode => Object.hash(
        maxExtentFactor,
        maxWidth,
        borderRadius,
        margin,
        enableStretch,
        edgeColor,
        barrierColor,
        barrierBlur,
        barrierLabel,
        scaleBackground,
      );
}
