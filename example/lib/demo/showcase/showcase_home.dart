import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/pages/demo_home.dart';
import 'package:dismissible_page_example/demo/scenarios/today.dart';
import 'package:dismissible_page_example/demo/showcase/maps.dart';
import 'package:dismissible_page_example/demo/showcase/music_player.dart';
import 'package:dismissible_page_example/demo/showcase/photos.dart';
import 'package:dismissible_page_example/demo/showcase/share_sheet.dart';
import 'package:dismissible_page_example/demo/showcase/short_video.dart';
import 'package:dismissible_page_example/demo/showcase/showcase_art.dart';
import 'package:dismissible_page_example/demo/showcase/stories.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:dismissible_page_example/demo/widgets/dismissible_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// A finished screen, built like the best known one of its kind.
enum Showcase {
  maps('Maps', 'A sheet over a map'),
  video('Short video', 'Shrinks for comments'),
  music('Music player', 'Grows from a mini bar'),
  today('Today', 'Cards become pages'),
  photos('Photos', 'Swipe, zoom, let go'),
  share('Share sheet', 'Sheets on sheets');

  const Showcase(this.title, this.subtitle);

  final String title;
  final String subtitle;

  void open(BuildContext context) {
    // These have drags of their own at every edge, or stay behind their sheets.
    void push(Widget page) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    void pushDismissible(Widget page) =>
        context.pushTransparentRoute(DismissibleScreen(child: page));

    switch (this) {
      case maps:
        push(const MapsPage());
      case video:
        push(const ShortVideoPage());
      case music:
        push(const MusicPage());
      case today:
        pushDismissible(const TodayPage());
      case photos:
        pushDismissible(const PhotoGalleryPage());
      case share:
        push(const ArticlePage());
    }
  }
}

/// The first tab: what the package can do, in screens everybody knows.
class ShowcaseHome extends StatelessWidget {
  const ShowcaseHome({super.key});

  static final _links = [
    (Icons.code_rounded, 'GitHub', 'https://github.com/Tkko'),
    (
      Icons.person_outline_rounded,
      'LinkedIn',
      'https://www.linkedin.com/in/thornike/'
    ),
    (
      Icons.inventory_2_outlined,
      'More packages',
      'https://pub.dev/publishers/tornike.dev/packages'
    ),
  ];

  @override
  Widget build(BuildContext context) => ListView(
        key: const PageStorageKey('showcase'),
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + 16,
          bottom: 24,
        ),
        children: [
          const HomeHeader(
            title: 'Dismissible',
            subtitle: 'Pages and sheets that follow your finger',
          ),
          const StoriesRow(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: GridView.builder(
              shrinkWrap: true,
              primary: false,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 240,
                mainAxisExtent: 226,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
              ),
              itemCount: Showcase.values.length,
              itemBuilder: (context, index) =>
                  _ShowcaseCard(showcase: Showcase.values[index]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (icon, label, url) in _links)
                  ActionChip(
                    avatar: Icon(icon, size: 18),
                    label: Text(label, style: DemoText.caption),
                    onPressed: () => launchUrl(Uri.parse(url)),
                  ),
              ],
            ),
          ),
        ],
      );
}

class _ShowcaseCard extends StatelessWidget {
  const _ShowcaseCard({required this.showcase});

  final Showcase showcase;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: Colors.white,
          elevation: 2,
          shadowColor: Colors.black12,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showcase.open(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child:
                      ExcludeSemantics(child: ShowcaseArt(showcase: showcase)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(showcase.title, style: DemoText.bodyStrong),
                      Text(
                        showcase.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DemoText.micro.copyWith(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
