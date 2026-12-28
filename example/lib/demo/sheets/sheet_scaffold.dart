import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/demo.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

final _colors = ColorScheme.fromSeed(
  seedColor: accentColor,
  primary: const Color(0xff007a41),
  surface: Colors.white,
);

/// The style of all sheet demos.
const sheetDemoStyle = DismissibleSheetStyle(
  barrierLabel: 'Close',
  edgeColor: Colors.white,
);

/// The colors and the font of the sheet demos.
ThemeData _themeOf(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.colorScheme == _colors) return theme;
  return theme.copyWith(
    colorScheme: _colors,
    textTheme: theme.textTheme.apply(fontFamily: DemoText.family),
    sliderTheme: const SliderThemeData(),
    // In line with the header.
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 20),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      tilePadding: EdgeInsets.symmetric(horizontal: 20),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xfff3f5f4),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        textStyle: DemoText.bodyStrong,
      ),
    ),
  );
}

/// The theme of the sheet demos, for a page.
class SheetDemoTheme extends StatelessWidget {
  const SheetDemoTheme({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Theme(data: _themeOf(context), child: child);
}

/// The surface of a sheet: a handle, a header, the content, and a footer that
/// stays below it.
///
/// It is as tall as its content, unless [child] fills the space it gets.
class SheetScaffold extends StatelessWidget {
  const SheetScaffold({
    required this.child,
    this.title,
    this.leading,
    this.actions = const [],
    this.footer,
    this.closeTooltip = 'Close',
    super.key,
  });

  final String? title;
  final Widget? leading;

  /// What is next to the title, before the button that closes the sheet.
  final List<Widget> actions;

  final Widget child;
  final Widget? footer;

  /// Null leaves the close button out.
  final String? closeTooltip;

  @override
  Widget build(BuildContext context) {
    final footer = this.footer;
    return SheetDemoTheme(
      child: Material(
        color: Colors.white,
        child: SafeArea(
          top: false,
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SheetHandle(),
                // In landscape, the keyboard leaves no room for it.
                if (title != null && constraints.maxHeight > 240)
                  _buildHeader(context, title!),
                Flexible(child: child),
                if (footer != null)
                  SafeArea(
                    top: false,
                    minimum: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: footer,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String title) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 8, 4),
        child: Row(
          children: [
            if (leading != null) leading!,
            Expanded(
              child: Text(
                title,
                style: DemoText.heading,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ...actions,
            if (closeTooltip != null)
              IconButton(
                tooltip: closeTooltip,
                // Asks a PopScope first, like a swipe does.
                onPressed: () => context.maybeCloseDismissibleSheet(),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
      );
}

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
        heightFactor: 1,
        child: Container(
          width: 40,
          height: 5,
          margin: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black12,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      );
}

/// Tells on the page what a sheet returned.
void showSheetResult(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
