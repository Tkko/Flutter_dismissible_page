import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/scenarios/demo_data.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:dismissible_page_example/demo/widgets/demo_image.dart';
import 'package:material_ui/material_ui.dart';

/// Like the sheets of iOS: the page behind steps back, and so does the first
/// sheet when a second one opens on top of it.
final _stackedStyle = sheetDemoStyle.copyWith(scaleBackground: true);

/// An article that is shared with sheets on top of each other.
class ArticlePage extends StatelessWidget {
  const ArticlePage({super.key});

  static const _paragraphs = [
    'Motion is how an interface explains itself. A page that follows your '
        'finger tells you it is physical, that it can be pushed away, and '
        'that it will come back if you change your mind.',
    'The best dismiss gestures borrow from the real world: they carry the '
        'speed you let go with, they settle without a hard stop, and they '
        'never trap you in a screen.',
    'Try dragging the share sheet from a few different heights, and flick it '
        'once. Notice how a quick flick closes it even from a short distance, '
        'while a slow drag has to travel further.',
  ];

  Future<void> _share(BuildContext context) async {
    final person = await context.showDismissibleSheet<String>(
      semanticLabel: 'Share',
      style: _stackedStyle,
      builder: (_, controller) => _ShareSheet(controller: controller),
    );
    if (person == null || !context.mounted) return;
    showSheetResult(context, 'Sent to $person');
  }

  @override
  Widget build(BuildContext context) {
    final photo = galleryPhotos[4];
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        ),
        actions: [
          IconButton(
            tooltip: 'Share',
            onPressed: () => _share(context),
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Text(
            'DESIGN NOTES',
            style: DemoText.microStrong
                .copyWith(letterSpacing: 2, color: const Color(0xff00a35a)),
          ),
          const SizedBox(height: 6),
          Text(
            'Why motion matters',
            style: DemoText.headlineLarge.copyWith(height: 1.15),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(height: 240, child: DemoImage(photo.asset)),
          ),
          const SizedBox(height: 20),
          for (final paragraph in _paragraphs)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                paragraph,
                style:
                    DemoText.body.copyWith(height: 1.7, color: Colors.black87),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShareSheet extends StatelessWidget {
  const _ShareSheet({required this.controller});

  final ScrollController controller;

  static const _targets = [
    ('Messages', Icons.chat_bubble_rounded, Color(0xff34c759)),
    ('Mail', Icons.mail_rounded, Color(0xff0a84ff)),
    ('Notes', Icons.sticky_note_2_rounded, Color(0xffffb800)),
    ('More', Icons.more_horiz_rounded, Color(0xff8e8e93)),
  ];

  Future<void> _choosePerson(BuildContext context) async {
    final person = await context.showDismissibleSheet<String>(
      semanticLabel: 'Send to',
      style: _stackedStyle,
      builder: (_, controller) => _PeopleSheet(controller: controller),
    );
    // This sheet closes with the one on top of it.
    if (person == null || !context.mounted) return;
    context.closeDismissibleSheet(person);
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Share',
        child: ListView(
          controller: controller,
          shrinkWrap: true,
          padding: EdgeInsets.only(
            top: 8,
            bottom: 12 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final (label, icon, color) in _targets)
                    GestureDetector(
                      onTap: () => _choosePerson(context),
                      child: Column(
                        children: [
                          Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Icon(icon, color: Colors.white, size: 28),
                          ),
                          const SizedBox(height: 6),
                          Text(label, style: DemoText.label),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final (icon, title) in const [
              (Icons.link_rounded, 'Copy link'),
              (Icons.bookmark_border_rounded, 'Read later'),
              (Icons.text_fields_rounded, 'Text size'),
              (Icons.print_outlined, 'Print'),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(title, style: DemoText.body),
                onTap: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      );
}

class _PeopleSheet extends StatelessWidget {
  const _PeopleSheet({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Send to',
        child: ListView(
          controller: controller,
          padding: EdgeInsets.only(
            bottom: 12 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            for (final contact in [...demoContacts, ...demoContacts])
              ListTile(
                onTap: () => Navigator.of(context).pop(contact.name),
                leading: CircleAvatar(
                  backgroundColor: contact.color.withValues(alpha: 0.18),
                  child: Text(
                    contact.initials,
                    style: DemoText.plainBold
                        .copyWith(color: contact.color, fontSize: 14),
                  ),
                ),
                title: Text(contact.name, style: DemoText.bodyStrong),
                subtitle: Text(
                  contact.preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DemoText.label.copyWith(color: Colors.black54),
                ),
              ),
          ],
        ),
      );
}
