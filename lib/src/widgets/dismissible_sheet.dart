part of '../dismissible_page.dart';

/// A sheet that is a part of the page, such as over a map or as a mini player.
///
/// What is behind it stays usable. Put it on top, for example as the last child
/// of a [Stack], where it takes all the space and rests at its [side].
///
/// It behaves like the modal sheet of [DismissibleSheetPage], but it is not a
/// route: it has no barrier, and the back button ignores it, unless you set
/// [collapseOnBack]. Without [onDismissed] it can't be dragged away, and resists below its smallest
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
    this.style = const DismissibleSheetStyle(),
    this.enableDrag = true,
    this.collapseOnBack = false,
    this.dismissKeyboardOnDrag = false,
    this.gesture = const DismissiblePageGesture.sheet(),
    this.motion = const DismissiblePageMotion.sheet(),
    this.semanticLabel,
    super.key,
  });

  /// How much of the keyboard is below the sheet around [context], modal or
  /// not, in logical pixels. Zero without a keyboard, or outside of a sheet.
  ///
  /// A sheet stays above the keyboard by itself, so [MediaQueryData.viewInsets]
  /// is empty in it. Use this to give the content less room while the user
  /// types, such as a smaller padding or no subtitle. [context] rebuilds when it
  /// changes.
  static double keyboardInsetOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetScope>()?.inset ?? 0;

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

  /// How large the sheet gets, and how it looks. It has no barrier, so that
  /// the values for what is behind a sheet do nothing here.
  final DismissibleSheetStyle style;

  /// See [DismissibleSheetPage.enableDrag].
  final bool enableDrag;

  /// Whether going back first moves the sheet to its smallest detent, if it is
  /// larger, and leaves the page only after that.
  ///
  /// Until then the page can't be left by a swipe from its side either, as with
  /// a [PopScope].
  final bool collapseOnBack;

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
      collapseOnBack: collapseOnBack,
      options: _SheetOptions(
        builder: builder,
        canDismiss: onDismissed != null,
        side: side,
        detents: detents,
        initialDetent: initialDetent,
        controller: sheetController,
        style: style,
        enableDrag: enableDrag,
        dismissKeyboardOnDrag: dismissKeyboardOnDrag,
        gesture: gesture,
        motion: motion,
        semanticLabel: semanticLabel,
      ),
    );
  }
}

/// Lays its [child] out in the visible part of the sheet around it.
///
/// A sheet with detents is always laid out at its largest one. At a smaller one
/// its lower part is below the screen, and with it a footer, or the middle of a
/// centered child. Put those in this widget:
///
/// ```dart
/// Stack(
///   children: [
///     Places(controller: controller),
///     const DismissibleSheetVisibleArea(
///       child: Align(
///         alignment: Alignment.bottomCenter,
///         child: DirectionsButton(),
///       ),
///     ),
///   ],
/// )
/// ```
///
/// It has to reach the edge at which the sheet leaves, such as the bottom of a
/// bottom sheet, and is laid out again whenever the sheet moves, so keep long
/// lists out of it. When the sheet is dragged below its smallest detent, [child]
/// leaves with it. Without detents, or outside of a sheet, it does nothing.
class DismissibleSheetVisibleArea extends StatelessWidget {
  /// Creates an area as large as what is visible of the sheet.
  const DismissibleSheetVisibleArea({required this.child, super.key});

  /// Usually an [Align] or a [Center].
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sheet = context.dependOnInheritedWidgetOfExactType<_SheetScope>();
    final arbiter = sheet?.arbiter();
    final media =
        sheet?.padsHidden ?? false ? MediaQuery.maybeOf(context) : null;
    return ListenableBuilder(
      listenable: arbiter ?? const AlwaysStoppedAnimation(0),
      builder: (context, child) {
        final toward = arbiter?._sheet?.toward ?? Offset.zero;
        final extent = arbiter?.hiddenExtent ?? 0;
        final hidden = EdgeInsets.fromLTRB(
          max(0, -toward.dx) * extent,
          max(0, -toward.dy) * extent,
          max(0, toward.dx) * extent,
          max(0, toward.dy) * extent,
        );
        final area = Padding(padding: hidden, child: child);
        if (media == null) return area;
        // It is no longer in the way here.
        return MediaQuery(
          data: media.copyWith(
            padding: (media.padding - hidden)
                .clamp(EdgeInsets.zero, EdgeInsetsGeometry.infinity)
                .resolve(TextDirection.ltr),
          ),
          child: area,
        );
      },
      child: child,
    );
  }
}
