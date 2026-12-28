import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/models/demo_settings.dart';
import 'package:dismissible_page_example/demo/pages/demo_home.dart';
import 'package:dismissible_page_example/demo/pages/motion_lab.dart';
import 'package:dismissible_page_example/demo/pages/properties_sheet.dart';
import 'package:dismissible_page_example/demo/pages/showcase_gallery.dart';
import 'package:dismissible_page_example/demo/scenarios/chat.dart';
import 'package:dismissible_page_example/demo/scenarios/dismissible_interactive_viewer.dart';
import 'package:dismissible_page_example/demo/scenarios/fade_dismiss.dart';
import 'package:dismissible_page_example/demo/scenarios/shop.dart';
import 'package:dismissible_page_example/demo/widgets/dismissible_screen.dart';
import 'package:dismissible_page_example/demo/widgets/scenario_card.dart';
import 'package:material_ui/material_ui.dart';

/// The home tab with everything about dismissible pages.
class PagesHome extends StatelessWidget {
  const PagesHome({super.key});

  void _open(BuildContext context, Widget page) =>
      context.pushTransparentRoute(DismissibleScreen(child: page));

  @override
  Widget build(BuildContext context) {
    final model = DemoSettings.of(context);
    return ListView(
      key: const PageStorageKey('pages'),
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + 16,
        bottom: 24,
      ),
      children: [
        HomeHeader(
          title: 'Pages',
          subtitle: 'Drag them away in any direction',
          actions: [
            IconButton.filledTonal(
              tooltip: 'Properties',
              onPressed: () => showPropertiesSheet(context),
              icon: const Icon(Icons.tune_rounded),
            ),
          ],
        ),
        MotionLabCard(pageModel: model),
        ScenarioCard(
          title: 'Product page',
          subtitle: 'A long page you can still pull down to close',
          icon: Icons.shopping_bag_rounded,
          color: const Color(0xff2ec4b6),
          tags: const ['Hero', 'Scrolling content', 'Pull from the top'],
          onTap: () => _open(context, const ShopPage()),
        ),
        ScenarioCard(
          title: 'Chat thread',
          subtitle: 'Swipe right anywhere to go back',
          icon: Icons.chat_bubble_rounded,
          color: const Color(0xff0a84ff),
          tags: const ['Horizontal', 'Swipe back', 'Keyboard'],
          onTap: () => _open(context, const ChatListPage()),
        ),
        ScenarioCard(
          title: 'Fade on dismiss',
          subtitle: 'The content fades out as you drag the page away',
          icon: Icons.opacity_rounded,
          color: const Color(0xff00b85f),
          tags: const ['Fade out', 'DismissiblePage.of'],
          onTap: () => context.pushTransparentRoute(const FadeDismissPage()),
        ),
        ScenarioCard(
          title: 'InteractiveViewer zoom',
          subtitle: 'Pinch and pan a photo, pull down from its top to close',
          icon: Icons.zoom_in_rounded,
          color: const Color(0xff00b4d8),
          tags: const ['Pinch to zoom', 'Overscroll'],
          onTap: () => context.pushTransparentRoute(const ZoomableImagePage()),
        ),
        ShowcaseGallery(pageModel: model),
      ],
    );
  }
}
