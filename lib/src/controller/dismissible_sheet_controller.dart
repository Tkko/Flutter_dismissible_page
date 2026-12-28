part of '../dismissible_page.dart';

/// Moves a sheet from code, and follows it.
///
/// It notifies its listeners whenever the sheet moves, appears or goes away. One
/// controller belongs to one sheet at a time.
///
/// Dispose of it when it is no longer needed. For a modal sheet, that can be
/// right after the `await` of its result, while it still leaves.
class DismissibleSheetController extends ChangeNotifier {
  _SheetViewState? _sheet;
  bool _isDisposed = false;

  /// Whether a sheet that is on screen uses this controller.
  bool get isAttached => _sheet != null;

  /// The detent at which the sheet rests, or to which it is moving.
  ///
  /// Null when the sheet has no detents, or is not on screen yet.
  DismissibleSheetDetent? get detent => _sheet?._arbiter?.detent;

  /// How much of the sheet is visible, in logical pixels, without its margin.
  ///
  /// It leaves out the [DismissibleSheetStyle.margin] at the edge that the sheet
  /// leaves to: with it, this is how far the sheet reaches from that edge, at
  /// every position. A floating sheet that is dragged out gets to 0.0 when only
  /// as much of it as the margin is left.
  ///
  /// It follows drags, snaps and the transition of a modal sheet, so that what
  /// is behind can make room for exactly what the sheet covers. It leaves out the
  /// keyboard below the sheet, and how much Android's back gesture shrinks it.
  double get extent => _sheet?._visibleExtent ?? 0;

  /// How far the sheet is open, from 0.0 at its smallest detent to 1.0 at its
  /// largest, such as to fade a mini player into the full one.
  ///
  /// It follows drags and snaps, but not the transition of a modal sheet. It
  /// stays at 0.0 while a sheet with several sizes is dragged away. One with a
  /// single size is always at 1.0, also then: use [extent] to follow it. Zero
  /// when the sheet is not on screen yet.
  double get expansion => _sheet?._expansion ?? 0;

  /// Moves the sheet to [detent], which has to be one of its detents.
  ///
  /// The sheet has to be on screen, see [isAttached]: a modal sheet is one frame
  /// after it was opened. Use its `initialDetent` to open it elsewhere.
  ///
  /// A drag in progress is cancelled. Does nothing while the sheet leaves. A
  /// [DismissibleSheet] that has left, but was not removed, comes back.
  void animateTo(DismissibleSheetDetent detent) {
    assert(isAttached, 'The controller is not attached to a sheet.');
    _sheet?._animateTo(detent);
  }

  /// Closes the sheet like a swipe does. Does nothing when the sheet can't be
  /// dismissed. The sheet has to be on screen, see [isAttached].
  void dismiss() {
    assert(isAttached, 'The controller is not attached to a sheet.');
    _sheet?._arbiter?.dismiss();
  }

  void _attach(_SheetViewState sheet) {
    _sheet = sheet;
    _notifyAfterFrame();
  }

  // The sheet that replaces this one can attach first.
  void _detach(_SheetViewState sheet) {
    if (_sheet != sheet) return;
    _sheet = null;
    _notifyAfterFrame();
  }

  // Sheets come and go while widgets are being built.
  void _notifyAfterFrame() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _notify());

  // The page that owns the controller can go before a modal sheet does.
  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
