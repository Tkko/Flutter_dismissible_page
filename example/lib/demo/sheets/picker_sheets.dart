import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

/// Two wheels that keep their own drags, in a sheet that returns a [Duration].
Future<void> openTimerSheet(BuildContext context) async {
  final time = await context.showDismissibleSheet<Duration>(
    semanticLabel: 'Set a timer',
    style: sheetDemoStyle,
    builder: (_, __) => const _TimerSheet(),
  );
  if (time == null || !context.mounted) return;
  showSheetResult(
    context,
    'Timer set for ${time.inHours} h ${time.inMinutes % 60} min',
  );
}

class _TimerSheet extends StatefulWidget {
  const _TimerSheet();

  @override
  State<_TimerSheet> createState() => _TimerSheetState();
}

class _TimerSheetState extends State<_TimerSheet> {
  int _hours = 0;
  int _minutes = 5;

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Set a timer',
        footer: FilledButton(
          onPressed: _hours + _minutes == 0
              ? null
              : () => Navigator.of(context)
                  .pop(Duration(hours: _hours, minutes: _minutes)),
          child: const Text('Start'),
        ),
        child: SizedBox(
          height: 180,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 44,
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: const Color(0xfff3f5f4),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _Wheel(
                      unit: 'h',
                      count: 24,
                      initial: _hours,
                      onChanged: (value) => setState(() => _hours = value),
                    ),
                  ),
                  Expanded(
                    child: _Wheel(
                      unit: 'min',
                      count: 60,
                      initial: _minutes,
                      onChanged: (value) => setState(() => _minutes = value),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

class _Wheel extends StatefulWidget {
  const _Wheel({
    required this.unit,
    required this.count,
    required this.initial,
    required this.onChanged,
  });

  final String unit;
  final int count;
  final int initial;
  final ValueChanged<int> onChanged;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final _controller =
      FixedExtentScrollController(initialItem: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListWheelScrollView.useDelegate(
        controller: _controller,
        physics: const FixedExtentScrollPhysics(),
        itemExtent: 44,
        diameterRatio: 1.4,
        overAndUnderCenterOpacity: 0.35,
        onSelectedItemChanged: widget.onChanged,
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: widget.count,
          builder: (context, index) => Center(
            child: FittedBox(
              child: Text(
                '$index ${widget.unit}',
                style: DemoText.heading,
              ),
            ),
          ),
        ),
      );
}

const _people = [
  'Ana Beridze',
  'Bruno Costa',
  'Chloe Martin',
  'Daniel Okafor',
  'Elene Kapanadze',
  'Felix Bauer',
  'Grace Kim',
  'Hugo Laurent',
  'Ines Moreau',
  'Jonas Weber',
  'Keti Lomidze',
  'Luka Maisuradze',
  'Mia Rossi',
  'Nino Gelashvili',
  'Oscar Nilsson',
  'Priya Shah',
  'Rafael Silva',
  'Sofia Novak',
  'Tom Becker',
  'Yuki Tanaka',
];

/// A search that keeps the height of the sheet, so the field stays under the
/// finger while the list gets shorter.
Future<void> openPeopleSheet(BuildContext context) async {
  final people = await context.showDismissibleSheet<Set<String>>(
    semanticLabel: 'Invite people',
    style: sheetDemoStyle,
    builder: (_, controller) => _PeopleSheet(controller: controller),
  );
  if (people == null || !context.mounted) return;
  showSheetResult(context, 'Invited ${people.join(', ')}');
}

class _PeopleSheet extends StatefulWidget {
  const _PeopleSheet({required this.controller});

  final ScrollController controller;

  @override
  State<_PeopleSheet> createState() => _PeopleSheetState();
}

class _PeopleSheetState extends State<_PeopleSheet> {
  final _picked = <String>{};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final results = [
      for (final name in _people)
        if (name.toLowerCase().contains(_query)) name,
    ];
    return SheetScaffold(
      title: 'Invite people',
      footer: FilledButton(
        onPressed:
            _picked.isEmpty ? null : () => Navigator.of(context).pop(_picked),
        child: Text(
          _picked.isEmpty ? 'Pick someone' : 'Invite ${_picked.length}',
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (text) =>
                  setState(() => _query = text.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: results.isEmpty
                // Scrolls, so that a pull on it still moves the sheet.
                ? SingleChildScrollView(
                    controller: widget.controller,
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Nobody called “$_query”',
                      textAlign: TextAlign.center,
                      style: DemoText.body.copyWith(color: Colors.black54),
                    ),
                  )
                : ListView.builder(
                    controller: widget.controller,
                    padding: EdgeInsets.zero,
                    itemCount: results.length,
                    itemBuilder: (context, index) {
                      final name = results[index];
                      return CheckboxListTile(
                        value: _picked.contains(name),
                        onChanged: (_) => setState(
                          () => _picked.remove(name) || _picked.add(name),
                        ),
                        secondary: CircleAvatar(child: Text(name[0])),
                        title: Text(name),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

typedef _Filter = ({RangeValues price, double distance, bool openNow});

/// Horizontal sliders in a sheet that leaves horizontally.
Future<void> openFilterSheet(BuildContext context) async {
  final filter = await context.showDismissibleSheet<_Filter>(
    side: DismissiblePageSide.end,
    semanticLabel: 'Filters',
    style: sheetDemoStyle.copyWith(maxWidth: 340, maxExtentFactor: 0.88),
    builder: (_, __) => const _FilterSheet(),
  );
  if (filter == null || !context.mounted) return;
  final (:price, :distance, :openNow) = filter;
  showSheetResult(
    context,
    '\$${price.start.round()} to \$${price.end.round()}, '
    'within ${distance.round()} km${openNow ? ', open now' : ''}',
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet();

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  RangeValues _price = const RangeValues(20, 80);
  double _distance = 5;
  bool _openNow = true;

  @override
  Widget build(BuildContext context) => SheetDemoTheme(
        child: Material(
          color: Colors.white,
          child: SafeArea(
            left: false,
            right: false,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('Filters', style: DemoText.heading),
                const SizedBox(height: 20),
                Text(
                  'Price: \$${_price.start.round()} to '
                  '\$${_price.end.round()}',
                  style: DemoText.bodyStrong,
                ),
                RangeSlider(
                  values: _price,
                  max: 100,
                  onChanged: (value) => setState(() => _price = value),
                ),
                const SizedBox(height: 12),
                Text(
                  'Within ${_distance.round()} km',
                  style: DemoText.bodyStrong,
                ),
                Slider(
                  value: _distance,
                  min: 1,
                  max: 20,
                  onChanged: (value) => setState(() => _distance = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Open now'),
                  value: _openNow,
                  onChanged: (value) => setState(() => _openNow = value),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(
                    (price: _price, distance: _distance, openNow: _openNow),
                  ),
                  child: const Text('Show results'),
                ),
              ],
            ),
          ),
        ),
      );
}
