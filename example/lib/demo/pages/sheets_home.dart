import 'package:dismissible_page_example/demo/demo.dart';
import 'package:dismissible_page_example/demo/pages/demo_home.dart';
import 'package:dismissible_page_example/demo/scenarios/sheet_lab.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_use_cases.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:dismissible_page_example/demo/widgets/scenario_card.dart';
import 'package:material_ui/material_ui.dart';

/// The home tab with everything about bottom, top and side sheets.
class SheetsHome extends StatelessWidget {
  const SheetsHome({super.key});

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return ListView(
      key: const PageStorageKey('sheets'),
      padding: EdgeInsets.only(top: padding.top + 16, bottom: 24),
      children: [
        const HomeHeader(
          title: 'Sheets',
          subtitle: 'Drag them, pull their lists, open the keyboard',
        ),
        ScenarioCard(
          title: 'Sheet lab',
          subtitle: 'Snap points, side and top sheets, over a live page',
          icon: Icons.layers_rounded,
          color: const Color(0xff34c759),
          tags: const ['Detents', 'Persistent', 'Controller'],
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SheetLabPage()),
          ),
        ),
        for (final category in SheetCategory.values)
          _CategorySection(category: category),
      ],
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.category});

  final SheetCategory category;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(category.label, style: DemoText.subheading),
          const SizedBox(height: 8),
          Material(
            color: Colors.white,
            elevation: 2,
            shadowColor: Colors.black12,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  for (final useCase in sheetUseCases)
                    if (useCase.category == category)
                      ListTile(
                        onTap: () => useCase.open(context),
                        leading: CircleAvatar(
                          backgroundColor: accentColor.withValues(alpha: 0.12),
                          foregroundColor:
                              Color.lerp(accentColor, Colors.black, 0.35),
                          child: Icon(useCase.icon, size: 20),
                        ),
                        title: Text(useCase.title, style: DemoText.bodyStrong),
                        subtitle: Text(
                          useCase.subtitle,
                          style: DemoText.label.copyWith(color: Colors.black54),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
