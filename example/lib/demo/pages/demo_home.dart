import 'package:dismissible_page_example/demo/demo.dart';
import 'package:dismissible_page_example/demo/pages/pages_home.dart';
import 'package:dismissible_page_example/demo/pages/sheets_home.dart';
import 'package:dismissible_page_example/demo/showcase/showcase_home.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

/// The home of the demo: finished screens first, then every feature.
class DemoHome extends StatefulWidget {
  const DemoHome({super.key});

  @override
  State<DemoHome> createState() => _DemoHomeState();
}

class _DemoHomeState extends State<DemoHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xfff7f8fa),
        bottomNavigationBar: NavigationBar(
          backgroundColor: Colors.white,
          indicatorColor: accentColor.withValues(alpha: 0.2),
          selectedIndex: _tab,
          onDestinationSelected: (tab) => setState(() => _tab = tab),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome),
              label: 'Showcase',
            ),
            NavigationDestination(
              icon: Icon(Icons.web_stories_outlined),
              selectedIcon: Icon(Icons.web_stories),
              label: 'Pages',
            ),
            NavigationDestination(
              icon: Icon(Icons.call_to_action_outlined),
              selectedIcon: Icon(Icons.call_to_action),
              label: 'Sheets',
            ),
          ],
        ),
        // Only the open tab is built, so that a Hero never flies to another.
        body: switch (_tab) {
          0 => const ShowcaseHome(),
          1 => const PagesHome(),
          _ => const SheetsHome(),
        },
      );
}

/// The title of a tab.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    required this.title,
    required this.subtitle,
    this.actions = const [],
    super.key,
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 12, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: DemoText.titleXLarge),
                  Text(
                    subtitle,
                    style: DemoText.caption.copyWith(color: Colors.black54),
                  ),
                ],
              ),
            ),
            ...actions,
          ],
        ),
      );
}
