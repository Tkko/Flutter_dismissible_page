part of '../dismissible_page.dart';

/// A sheet that is a part of the page, such as over a map or as a mini player.
///
/// What is behind it stays usable. Put it on top, for example as the last child
/// of a [Stack], where it takes all the space and rests at its [side].
///
/// It behaves like the modal sheet of [DismissibleSheetPage], but it is not a
/// route: it has no barrier, and the back button ignores it. Without
/// [onDismissed] it can't be dragged away, and resists below its smallest
/// detent.
class DismissibleSheet extends StatelessWidget {
  /// Creates a persistent sheet.
  const DismissibleSheet({
    required this.builder,
    this.onDismissed,
    this.side = DismissiblePageSide.down,
    this.detents,
    this.initialDetent,
    this.sheetController,
    this.maxExtentFactor = 0.9,
    this.maxWidth = 640,
    this.borderRadius,
    this.margin = EdgeInsets.zero,
    this.enableDrag = true,
    this.enableStretch = true,
    this.dismissKeyboardOnDrag = false,
    this.gesture = const DismissiblePageGesture.sheet(),
    this.motion = const DismissiblePageMotion(),
    this.semanticLabel,
    super.key,
  })  : assert(
          maxExtentFactor > 0 && maxExtentFactor <= 1,
          'maxExtentFactor must be greater than 0.0 and at most 1.0',
        ),
        assert(maxWidth > 0, 'maxWidth must be greater than 0');

  /// Builds the content of the sheet.
  final DismissibleSheetBuilder builder;

  /// Called when the sheet was dragged away and has left the screen. Remove it
  /// then, or bring it back later with [DismissibleSheetController.animateTo].
  /// Null keeps the sheet on screen.
  final VoidCallback? onDismissed;

  /// See [DismissibleSheetPage.side].
  final DismissiblePageSide side;

  /// See [DismissibleSheetPage.detents].
  final List<DismissibleSheetDetent>? detents;

  /// See [DismissibleSheetPage.initialDetent].
  final DismissibleSheetDetent? initialDetent;

  /// See [DismissibleSheetPage.sheetController].
  final DismissibleSheetController? sheetController;

  /// See [DismissibleSheetPage.maxExtentFactor].
  final double maxExtentFactor;

  /// See [DismissibleSheetPage.maxWidth].
  final double maxWidth;

  /// See [DismissibleSheetPage.borderRadius].
  final BorderRadiusGeometry? borderRadius;

  /// See [DismissibleSheetPage.margin].
  final EdgeInsetsGeometry margin;

  /// See [DismissibleSheetPage.enableDrag].
  final bool enableDrag;

  /// See [DismissibleSheetPage.enableStretch].
  final bool enableStretch;

  /// See [DismissibleSheetPage.dismissKeyboardOnDrag].
  final bool dismissKeyboardOnDrag;

  /// See [DismissibleSheetPage.gesture].
  final DismissiblePageGesture gesture;

  /// See [DismissibleSheetPage.motion].
  final DismissiblePageMotion motion;

  /// See [DismissibleSheetPage.semanticLabel].
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    assert(_SheetOptions.debugCheck(detents, initialDetent));
    return _SheetView(
      // It leaves first, and is reported when it is gone.
      onDismissed: () {},
      onExited: () => onDismissed?.call(),
      options: _SheetOptions(
        builder: builder,
        canDismiss: onDismissed != null,
        side: side,
        detents: detents,
        initialDetent: initialDetent,
        controller: sheetController,
        maxExtentFactor: maxExtentFactor,
        maxWidth: maxWidth,
        borderRadius: borderRadius,
        margin: margin,
        enableDrag: enableDrag,
        enableStretch: enableStretch,
        dismissKeyboardOnDrag: dismissKeyboardOnDrag,
        gesture: gesture,
        motion: motion,
        semanticLabel: semanticLabel,
      ),
    );
  }
}
