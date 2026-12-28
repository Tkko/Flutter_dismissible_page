import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

/// Starts as tall as a spinner, and grows with what was loaded.
void openStopsSheet(BuildContext context) => context.showDismissibleSheet<void>(
      semanticLabel: 'Nearby stops',
      style: sheetDemoStyle,
      builder: (_, controller) => _StopsSheet(controller: controller),
    );

class _StopsSheet extends StatefulWidget {
  const _StopsSheet({required this.controller});

  final ScrollController controller;

  @override
  State<_StopsSheet> createState() => _StopsSheetState();
}

class _StopsSheetState extends State<_StopsSheet> {
  int _attempts = 0;
  late Future<List<String>> _stops = _load();

  // The first attempt fails, to show the error.
  Future<List<String>> _load() {
    final isFirst = _attempts++ == 0;
    return Future.delayed(const Duration(milliseconds: 1200), () {
      if (isFirst) throw StateError('offline');
      return [for (var i = 1; i <= 30; i++) 'Stop $i'];
    });
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Nearby stops',
        child: AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: FutureBuilder(
            future: _stops,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 140,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final stops = snapshot.data;
              if (stops == null) {
                return _LoadError(
                  onRetry: () => setState(() {
                    _stops = _load();
                  }),
                );
              }
              return ListView.builder(
                controller: widget.controller,
                shrinkWrap: true,
                itemCount: stops.length,
                itemBuilder: (context, index) => ListTile(
                  leading: const Icon(Icons.directions_bus_outlined),
                  title: Text(stops[index]),
                  trailing: Text('${index * 2 + 1} min'),
                ),
              );
            },
          ),
        ),
      );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 40, color: Colors.black38),
              const SizedBox(height: 8),
              const Text('You seem to be offline', style: DemoText.body),
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ),
        ),
      );
}

/// Sections that unfold. The sheet grows with them, and scrolls when it is as
/// tall as it gets.
Future<void> openOrderSheet(BuildContext context) async {
  final isPaid = await context.showDismissibleSheet<bool>(
    semanticLabel: 'Order summary',
    style: sheetDemoStyle,
    builder: (_, controller) => _OrderSheet(controller: controller),
  );
  if (!(isPaid ?? false) || !context.mounted) return;
  showSheetResult(context, 'Paid \$146');
}

class _OrderSheet extends StatelessWidget {
  const _OrderSheet({required this.controller});

  final ScrollController controller;

  static const _items = [
    ('Alpine Lake', 48),
    ('Golden Valley', 56),
    ('Forest Path', 42),
  ];

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Order summary',
        footer: FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Pay \$146'),
        ),
        child: SingleChildScrollView(
          controller: controller,
          child: Column(
            children: [
              ExpansionTile(
                title: const Text('3 prints'),
                children: [
                  for (final (name, price) in _items)
                    ListTile(title: Text(name), trailing: Text('\$$price')),
                ],
              ),
              const ExpansionTile(
                title: Text('Delivery'),
                children: [
                  ListTile(
                    leading: Icon(Icons.local_shipping_outlined),
                    title: Text('Arrives on Friday'),
                    subtitle: Text('Rolled in a tube, free of charge'),
                  ),
                ],
              ),
              ExpansionTile(
                title: const Text('Terms of sale'),
                children: [
                  for (var i = 1; i <= 12; i++)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: Text(
                        '$i. Prints are made to order and leave the studio '
                        'within three days. You can return one in its tube '
                        'for 30 days, and we pay for the way back.',
                        style: DemoText.bodySmall,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
}
