import 'package:dismissible_page_example/demo/sheets/control_sheets.dart';
import 'package:dismissible_page_example/demo/sheets/form_sheets.dart';
import 'package:dismissible_page_example/demo/sheets/loading_sheets.dart';
import 'package:dismissible_page_example/demo/sheets/navigation_sheets.dart';
import 'package:dismissible_page_example/demo/sheets/picker_sheets.dart';
import 'package:dismissible_page_example/demo/sheets/scrolling_sheets.dart';
import 'package:material_ui/material_ui.dart';

/// What a sheet use case shows.
enum SheetCategory {
  forms('Forms'),
  pickers('Picking a result'),
  loading('Loading and growing'),
  scrolling('Scrolling'),
  navigation('Navigation'),
  control('Controlled from code');

  const SheetCategory(this.label);

  final String label;
}

/// A realistic sheet that the demo can open.
@immutable
class SheetUseCase {
  const SheetUseCase({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.category,
    required this.open,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final SheetCategory category;

  /// Opens the sheet, or the page that it is a part of. The navigator and,
  /// for a result, the scaffold around `context` are used.
  final void Function(BuildContext context) open;
}

/// Every use case, sorted by category.
const List<SheetUseCase> sheetUseCases = [
  SheetUseCase(
    title: 'New address',
    subtitle: 'Six fields, validation and a button that stays in reach',
    icon: Icons.home_outlined,
    category: SheetCategory.forms,
    open: openAddressSheet,
  ),
  SheetUseCase(
    title: 'Unsaved note',
    subtitle: 'Asks before a swipe, a tap outside or back loses it',
    icon: Icons.edit_note,
    category: SheetCategory.forms,
    open: openNoteSheet,
  ),
  SheetUseCase(
    title: 'Sign here',
    subtitle: 'Draw in any direction while the sheet stays put',
    icon: Icons.draw_outlined,
    category: SheetCategory.forms,
    open: openSignatureSheet,
  ),
  SheetUseCase(
    title: 'Set a timer',
    subtitle: 'Wheels that turn while the sheet stays put',
    icon: Icons.timer_outlined,
    category: SheetCategory.pickers,
    open: openTimerSheet,
  ),
  SheetUseCase(
    title: 'Invite people',
    subtitle: 'Search and pick several, also with no results',
    icon: Icons.group_add_outlined,
    category: SheetCategory.pickers,
    open: openPeopleSheet,
  ),
  SheetUseCase(
    title: 'Filters',
    subtitle: 'A side sheet with sliders that go the same way',
    icon: Icons.tune,
    category: SheetCategory.pickers,
    open: openFilterSheet,
  ),
  SheetUseCase(
    title: 'Nearby stops',
    subtitle: 'Loads, fails once, then grows into a long list',
    icon: Icons.directions_bus_outlined,
    category: SheetCategory.loading,
    open: openStopsSheet,
  ),
  SheetUseCase(
    title: 'Order summary',
    subtitle: 'Sections that unfold until the sheet has to scroll',
    icon: Icons.receipt_long_outlined,
    category: SheetCategory.loading,
    open: openOrderSheet,
  ),
  SheetUseCase(
    title: 'Activity',
    subtitle: 'Tabs with a list each, one of them to refresh',
    icon: Icons.notifications_none,
    category: SheetCategory.scrolling,
    open: openActivitySheet,
  ),
  SheetUseCase(
    title: 'Place details',
    subtitle: 'A carousel, and a button that stays at the bottom',
    icon: Icons.place_outlined,
    category: SheetCategory.scrolling,
    open: openPlaceSheet,
  ),
  SheetUseCase(
    title: 'Support chat',
    subtitle: 'A reversed list above a message field',
    icon: Icons.chat_bubble_outline,
    category: SheetCategory.scrolling,
    open: openChatSheet,
  ),
  SheetUseCase(
    title: 'Up next',
    subtitle: 'Hold to reorder songs, with a volume slider',
    icon: Icons.queue_music,
    category: SheetCategory.scrolling,
    open: openQueueSheet,
  ),
  SheetUseCase(
    title: 'Checkout',
    subtitle: 'Three steps with a navigator of their own',
    icon: Icons.shopping_bag_outlined,
    category: SheetCategory.navigation,
    open: openCheckoutSheet,
  ),
  SheetUseCase(
    title: 'Photo actions',
    subtitle: 'Opens a menu, a dialog and more sheets',
    icon: Icons.photo_outlined,
    category: SheetCategory.navigation,
    open: openPhotoSheet,
  ),
  SheetUseCase(
    title: 'Library',
    subtitle: 'Sheets as pages of a declarative navigator',
    icon: Icons.menu_book_outlined,
    category: SheetCategory.navigation,
    open: openLibraryPage,
  ),
  SheetUseCase(
    title: 'Mini player',
    subtitle: 'Stays over the page and grows to cover it',
    icon: Icons.play_circle_outline,
    category: SheetCategory.control,
    open: openPlayerPage,
  ),
  SheetUseCase(
    title: 'Upload',
    subtitle: 'Can only be closed once the work is done',
    icon: Icons.cloud_upload_outlined,
    category: SheetCategory.control,
    open: openUploadSheet,
  ),
];
