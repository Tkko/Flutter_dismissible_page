import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

/// Steps in a navigator of their own. Back goes one step back, and a swipe or a
/// tap outside closes all of them.
Future<void> openCheckoutSheet(BuildContext context) async {
  final delivery = await context.showDismissibleSheet<String>(
    semanticLabel: 'Checkout',
    style: sheetDemoStyle.copyWith(maxExtentFactor: 0.75),
    builder: (_, controller) => _CheckoutSheet(controller: controller),
  );
  if (delivery == null || !context.mounted) return;
  showSheetResult(context, 'Ordered with $delivery delivery');
}

class _CheckoutSheet extends StatefulWidget {
  const _CheckoutSheet({required this.controller});

  final ScrollController controller;

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  final _steps = GlobalKey<NavigatorState>();

  void _push(WidgetBuilder builder) =>
      _steps.currentState!.push(MaterialPageRoute<void>(builder: builder));

  Widget _cart(BuildContext context) => _CheckoutStep(
        title: 'Your bag',
        controller: widget.controller,
        items: [
          for (var i = 1; i <= 20; i++)
            ListTile(title: Text('Print $i'), trailing: Text('\$${30 + i}')),
        ],
        action: 'Choose delivery',
        onAction: () => _push(_delivery),
      );

  Widget _delivery(BuildContext context) => _CheckoutStep(
        title: 'Delivery',
        controller: widget.controller,
        items: [
          for (final (name, time) in const [
            ('standard', 'Arrives on Friday'),
            ('express', 'Arrives tomorrow'),
            ('pickup', 'Ready in two hours'),
          ])
            ListTile(
              title: Text('${name[0].toUpperCase()}${name.substring(1)}'),
              subtitle: Text(time),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _push((context) => _review(context, name)),
            ),
        ],
      );

  Widget _review(BuildContext context, String delivery) => _CheckoutStep(
        title: 'Review',
        controller: widget.controller,
        items: [
          const ListTile(title: Text('20 prints'), trailing: Text('\$810')),
          ListTile(title: const Text('Delivery'), trailing: Text(delivery)),
        ],
        action: 'Place order',
        // The context of this state is above the steps.
        onAction: () => Navigator.of(this.context).pop(delivery),
      );

  @override
  Widget build(BuildContext context) => SheetDemoTheme(
        child: Material(
          color: Colors.white,
          child: NavigatorPopHandler(
            onPopWithResult: (_) => _steps.currentState!.maybePop(),
            child: Navigator(
              key: _steps,
              onGenerateRoute: (_) => MaterialPageRoute<void>(builder: _cart),
            ),
          ),
        ),
      );
}

class _CheckoutStep extends StatelessWidget {
  const _CheckoutStep({
    required this.title,
    required this.controller,
    required this.items,
    this.action,
    this.onAction,
  });

  final String title;
  final ScrollController controller;
  final List<Widget> items;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: title,
        // The steps have a back button instead.
        closeTooltip: null,
        leading: Navigator.of(context).canPop() ? const BackButton() : null,
        footer: action == null
            ? null
            : FilledButton(onPressed: onAction, child: Text(action!)),
        child: ListView(controller: controller, children: items),
      );
}

/// A small sheet that opens a menu, a dialog, and more sheets: one on top of
/// it, and one in its place.
void openPhotoSheet(BuildContext context) => context.showDismissibleSheet<void>(
      semanticLabel: 'Photo actions',
      style: sheetDemoStyle,
      builder: (_, controller) => _PhotoSheet(
        controller: controller,
        page: context,
        onDeleted: (name) => showSheetResult(context, '$name deleted'),
      ),
    );

class _PhotoSheet extends StatefulWidget {
  const _PhotoSheet({
    required this.controller,
    required this.page,
    required this.onDeleted,
  });

  final ScrollController controller;

  /// Outlives the sheet, so it can show another one and its result.
  final BuildContext page;

  final ValueChanged<String> onDeleted;

  @override
  State<_PhotoSheet> createState() => _PhotoSheetState();
}

class _PhotoSheetState extends State<_PhotoSheet> {
  String _name = 'Alpine lake';
  String _size = 'Original';

  Future<void> _rename() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _RenameDialog(name: _name),
    );
    if (name != null && mounted) setState(() => _name = name);
  }

  Future<void> _delete() async {
    final isSure = await context.showDismissibleSheet<bool>(
      semanticLabel: 'Delete photo',
      style: sheetDemoStyle.copyWith(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        borderRadius: BorderRadius.circular(28),
      ),
      builder: (_, controller) => _DeleteSheet(controller: controller),
    );
    if (!(isSure ?? false) || !mounted) return;
    Navigator.of(context).pop();
    widget.onDeleted(_name);
  }

  // Closes this sheet and opens another one, both at the same time.
  Future<void> _move() async {
    final page = widget.page;
    Navigator.of(context).pop();
    final album = await page.showDismissibleSheet<String>(
      semanticLabel: 'Move to album',
      style: sheetDemoStyle,
      builder: (_, controller) => _AlbumSheet(controller: controller),
    );
    if (album == null || !page.mounted) return;
    showSheetResult(page, 'Moved to $album');
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: _name,
        child: SingleChildScrollView(
          controller: widget.controller,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_size_select_large),
                  title: const Text('Size'),
                  trailing: PopupMenuButton<String>(
                    initialValue: _size,
                    onSelected: (size) => setState(() => _size = size),
                    itemBuilder: (_) => [
                      for (final size in ['Small', 'Medium', 'Original'])
                        PopupMenuItem(value: size, child: Text(size)),
                    ],
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_size),
                        const Icon(Icons.arrow_drop_down),
                      ],
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Rename'),
                  onTap: _rename,
                ),
                ListTile(
                  leading: const Icon(Icons.drive_file_move_outline),
                  title: const Text('Move to album'),
                  onTap: _move,
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Delete'),
                  onTap: _delete,
                ),
              ],
            ),
          ),
        ),
      );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.name});

  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Rename photo'),
        content: TextField(controller: _name, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_name.text),
            child: const Text('Rename'),
          ),
        ],
      );
}

class _DeleteSheet extends StatelessWidget {
  const _DeleteSheet({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) => SheetDemoTheme(
        child: Material(
          color: Colors.white,
          child: SingleChildScrollView(
            controller: controller,
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Text('Delete this photo?', style: DemoText.leadMedium),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xffc62828),
                  ),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Delete for good'),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Keep it'),
                ),
              ],
            ),
          ),
        ),
      );
}

class _AlbumSheet extends StatelessWidget {
  const _AlbumSheet({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Move to album',
        child: ListView(
          controller: controller,
          shrinkWrap: true,
          children: [
            for (final album in ['Summer', 'Mountains', 'Family', 'Prints'])
              ListTile(
                leading: const Icon(Icons.photo_album_outlined),
                title: Text(album),
                onTap: () => Navigator.of(context).pop(album),
              ),
          ],
        ),
      );
}

/// A page with a navigator of its own, whose pages follow from its state.
void openLibraryPage(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const LibraryPage()));

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  static const _books = ['The long way', 'Night garden', 'Salt and paper'];

  final _navigator = GlobalKey<NavigatorState>();
  String? _book;
  bool _showsNotes = false;

  void _removed(Page<Object?> page) {
    // The page of a sheet that was swiped away, tapped away or popped.
    if (page.key == const ValueKey('notes')) {
      setState(() => _showsNotes = false);
    } else if (page.key == const ValueKey('book')) {
      setState(() => _book = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    return SheetDemoTheme(
      child: NavigatorPopHandler(
        onPopWithResult: (_) => _navigator.currentState!.maybePop(),
        child: Navigator(
          key: _navigator,
          onDidRemovePage: _removed,
          pages: [
            MaterialPage<void>(
              key: const ValueKey('library'),
              child: _LibraryList(
                books: _books,
                open: book,
                onClose: () => Navigator.of(context).pop(),
                onOpen: (book) => setState(() => _book = book),
              ),
            ),
            if (book != null)
              DismissibleSheetPage<void>(
                key: const ValueKey('book'),
                semanticLabel: book,
                style: sheetDemoStyle,
                builder: (_, controller) => _BookSheet(
                  book: book,
                  controller: controller,
                  onNotes: () => setState(() => _showsNotes = true),
                ),
              ),
            if (book != null && _showsNotes)
              DismissibleSheetPage<void>(
                key: const ValueKey('notes'),
                semanticLabel: 'Notes',
                style: sheetDemoStyle,
                builder: (_, controller) => SheetScaffold(
                  title: 'Notes',
                  child: ListView(
                    controller: controller,
                    shrinkWrap: true,
                    children: [
                      for (var i = 1; i <= 3; i++)
                        ListTile(title: Text('Note $i about $book')),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LibraryList extends StatelessWidget {
  const _LibraryList({
    required this.books,
    required this.open,
    required this.onClose,
    required this.onOpen,
  });

  final List<String> books;
  final String? open;
  final VoidCallback onClose;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: onClose),
          title: const Text('Library', style: DemoText.heading),
        ),
        body: ListView(
          children: [
            for (final book in books)
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(book),
                selected: book == open,
                onTap: () => onOpen(book),
              ),
          ],
        ),
      );
}

class _BookSheet extends StatelessWidget {
  const _BookSheet({
    required this.book,
    required this.controller,
    required this.onNotes,
  });

  final String book;
  final ScrollController controller;
  final VoidCallback onNotes;

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: book,
        footer: FilledButton(onPressed: onNotes, child: const Text('Notes')),
        child: SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: const Text(
            'The sheet is a page of the navigator. It is there because the '
            'state says so, and the state hears when it is swiped away.',
            style: DemoText.body,
          ),
        ),
      );
}
