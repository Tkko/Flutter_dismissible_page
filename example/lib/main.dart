import 'package:dismissible_page/dismissible_page.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const MaterialApp(home: SimpleExample()));

/// The smallest example of a page and of a sheet that are dragged away.
/// For finished screens see the `demo` folder.
class SimpleExample extends StatelessWidget {
  const SimpleExample({super.key});

  static const imagePath = 'assets/images/home_1.webp';

  Future<void> _openSheet(BuildContext context) async {
    final picked = await context.showDismissibleSheet<int>(
      semanticLabel: 'Items',
      // Leave this out for a sheet that is as tall as its content.
      detents: const [
        DismissibleSheetDetent.fraction(0.5),
        DismissibleSheetDetent.fullPage(),
      ],
      builder: (context, controller) => Material(
        child: ListView.builder(
          // Lets a pull on the list move the sheet.
          controller: controller,
          itemCount: 40,
          itemBuilder: (context, index) => ListTile(
            title: Text('Item ${index + 1}'),
            onTap: () => Navigator.of(context).pop(index + 1),
          ),
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('You picked item $picked')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Dismissible Page')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: GestureDetector(
                    // The route is transparent, so the page below shows while
                    // this one is dragged away.
                    onTap: () => context.pushTransparentRoute(
                      const DetailsPage(imagePath: imagePath),
                    ),
                    child: Hero(
                      tag: imagePath,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(imagePath, fit: BoxFit.cover),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SafeArea(
                child: FilledButton(
                  onPressed: () => _openSheet(context),
                  child: const Text('Open a sheet'),
                ),
              ),
            ],
          ),
        ),
      );
}

class DetailsPage extends StatelessWidget {
  const DetailsPage({required this.imagePath, super.key});

  final String imagePath;

  @override
  Widget build(BuildContext context) => DismissiblePage(
        onDismissed: () => Navigator.of(context).pop(),
        // Everything below is optional.
        direction: DismissiblePageDismissDirection.all,
        borderRadius: const DismissiblePageRadius.transition(from: 0, to: 24),
        motion: const DismissiblePageMotion(thresholdHaptics: true),
        child: Scaffold(
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              Hero(
                tag: imagePath,
                child: Image.asset(imagePath, fit: BoxFit.cover),
              ),
              for (var i = 1; i <= 40; i++) ListTile(title: Text('Item $i')),
            ],
          ),
        ),
      );
}
