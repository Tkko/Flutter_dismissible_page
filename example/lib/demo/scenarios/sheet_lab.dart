import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

/// The modal sheets that [SheetLabPage] opens.
enum SheetKind {
  snap('Snap points'),
  page('Becomes a page'),
  growing('Grows'),
  floating('Floating, blurred'),
  scaled('Scaled background'),
  hero('With a Hero'),
  side('Side'),
  top('Top');

  const SheetKind(this.label);

  final String label;
}

/// Every kind of modal sheet, and a persistent one that stays on the page.
class SheetLabPage extends StatefulWidget {
  const SheetLabPage({super.key});

  @override
  State<SheetLabPage> createState() => _SheetLabPageState();
}

class _SheetLabPageState extends State<SheetLabPage> {
  static const _peek = DismissibleSheetDetent.pixels(130);
  static const _half = DismissibleSheetDetent.fraction(0.5);
  static const _full = DismissibleSheetDetent.fraction(0.9);

  final _places = DismissibleSheetController();

  @override
  void dispose() {
    _places.dispose();
    super.dispose();
  }

  void _open(SheetKind kind) {
    Widget list(BuildContext _, ScrollController controller) =>
        SheetLabContent(title: kind.label, controller: controller);
    switch (kind) {
      case SheetKind.snap:
        context.showDismissibleSheet<void>(
          style: sheetDemoStyle,
          detents: const [DismissibleSheetDetent.fraction(0.3), _half, _full],
          initialDetent: _half,
          semanticLabel: kind.label,
          builder: list,
        );
      case SheetKind.page:
        context.showDismissibleSheet<void>(
          style: sheetDemoStyle,
          detents: const [
            DismissibleSheetDetent.fraction(0.4),
            DismissibleSheetDetent.fullPage(),
          ],
          semanticLabel: kind.label,
          builder: list,
        );
      case SheetKind.growing:
        context.showDismissibleSheet<void>(
          style: sheetDemoStyle,
          builder: (_, controller) => _GrowingContent(
            title: kind.label,
            controller: controller,
          ),
        );
      case SheetKind.floating:
        context.showDismissibleSheet<void>(
          style: sheetDemoStyle.copyWith(
            maxExtentFactor: 0.6,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 28),
            borderRadius: BorderRadius.circular(28),
            barrierBlur: 8,
          ),
          builder: list,
        );
      case SheetKind.scaled:
        context.showDismissibleSheet<void>(
          style: sheetDemoStyle.copyWith(scaleBackground: true),
          builder: list,
        );
      case SheetKind.hero:
        context.showDismissibleSheet<void>(
          style: sheetDemoStyle,
          enableHeroes: true,
          builder: (_, controller) => SheetLabContent(
            title: kind.label,
            controller: controller,
            leading: const _HeroDot(size: 72),
          ),
        );
      case SheetKind.side:
        context.showDismissibleSheet<void>(
          side: DismissiblePageSide.end,
          style: sheetDemoStyle.copyWith(
            maxWidth: 320,
            maxExtentFactor: 0.85,
          ),
          builder: list,
        );
      case SheetKind.top:
        context.showDismissibleSheet<void>(
          style: sheetDemoStyle,
          side: DismissiblePageSide.up,
          builder: (_, __) => SheetLabContent(title: kind.label),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffdfeee3),
      appBar: AppBar(
        title: const Text('Sheet lab'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: _HeroDot(size: 32),
          ),
        ],
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final kind in SheetKind.values)
                  FilledButton(
                    onPressed: () => _open(kind),
                    child: Text(kind.label),
                  ),
              ],
            ),
          ),
          DismissibleSheet(
            sheetController: _places,
            semanticLabel: 'Nearby places',
            detents: const [_peek, _half, _full],
            builder: (context, controller) => SheetLabContent(
              title: 'Nearby places',
              controller: controller,
              trailing: ListenableBuilder(
                listenable: _places,
                builder: (_, __) {
                  final isOpen =
                      _places.detent != null && _places.detent != _peek;
                  return IconButton(
                    tooltip: isOpen ? 'Collapse' : 'Expand',
                    onPressed: () => _places.animateTo(isOpen ? _peek : _full),
                    icon: Icon(isOpen ? Icons.expand_more : Icons.expand_less),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroDot extends StatelessWidget {
  const _HeroDot({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: const Hero(
          tag: 'sheet-lab-dot',
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xff34c759),
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
}

/// Starts with two items, and animates its height as more are added.
class _GrowingContent extends StatefulWidget {
  const _GrowingContent({required this.title, required this.controller});

  final String title;
  final ScrollController controller;

  @override
  State<_GrowingContent> createState() => _GrowingContentState();
}

class _GrowingContentState extends State<_GrowingContent> {
  int _count = 2;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(widget.title, style: DemoText.heading),
                    ),
                    IconButton(
                      tooltip: 'Remove item',
                      onPressed:
                          _count > 1 ? () => setState(() => _count--) : null,
                      icon: const Icon(Icons.remove),
                    ),
                    IconButton(
                      tooltip: 'Add item',
                      onPressed: () => setState(() => _count++),
                      icon: const Icon(Icons.add),
                    ),
                    IconButton(
                      tooltip: 'Close sheet',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView.builder(
                  controller: widget.controller,
                  shrinkWrap: true,
                  itemCount: _count,
                  itemBuilder: (_, index) => ListTile(
                    leading: CircleAvatar(child: Text('${index + 1}')),
                    title: Text('Item ${index + 1}'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

/// A surface with a header, and a list if there is a [controller].
class SheetLabContent extends StatelessWidget {
  const SheetLabContent({
    required this.title,
    this.controller,
    this.leading,
    this.trailing,
    super.key,
  });

  final String title;
  final ScrollController? controller;
  final Widget? leading;

  /// A close button by default.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    return Material(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
              child: Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 16)],
                  Expanded(child: Text(title, style: DemoText.heading)),
                  trailing ??
                      IconButton(
                        tooltip: 'Close sheet',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                ],
              ),
            ),
            if (controller == null)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 28),
                child: Text('Swipe up to close', style: DemoText.caption),
              )
            else
              Expanded(
                child: ListView.builder(
                  controller: controller,
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: 40,
                  itemBuilder: (_, index) => ListTile(
                    leading: CircleAvatar(child: Text('${index + 1}')),
                    title: Text('Place ${index + 1}'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
