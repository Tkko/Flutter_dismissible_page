part of '../dismissible_page.dart';

/// Moves a sheet from code, and follows it.
///
/// It notifies its listeners whenever the sheet moves, appears or goes away. One
/// controller belongs to one sheet at a time. Dispose of it when it is no longer needed.
class DismissibleSheetController extends ChangeNotifier {
  _SheetViewState? _sheet;
  bool _isDisposed = false;

  /// Whether a sheet uses this controller.
  bool get isAttached => _sheet != null;

  /// The detent at which the sheet rests, or to which it is moving.
  ///
  /// Null when the sheet has no detents, or is not on screen yet.
  DismissibleSheetDetent? get detent => _sheet?._arbiter?.detent;

  /// How much of the sheet is visible, in logical pixels, without its margin.
  ///
  /// It follows drags and snaps, but not the transition of a modal sheet.
  double get extent => _sheet?._visibleExtent ?? 0;

  /// Moves the sheet to [detent], which has to be one of its detents.
  ///
  /// A drag in progress is cancelled. Does nothing while the sheet leaves. A
  /// [DismissibleSheet] that has left, but was not removed, comes back.
  void animateTo(DismissibleSheetDetent detent) {
    assert(isAttached, 'The controller is not attached to a sheet.');
    _sheet?._animateTo(detent);
  }

  /// Closes the sheet like a swipe does. Does nothing when the sheet can't be
  /// dismissed.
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
