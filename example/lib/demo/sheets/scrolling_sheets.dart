import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/demo.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

/// Tabs whose lists share the controller of the sheet, and one that has a
/// pull-to-refresh instead.
void openActivitySheet(BuildContext context) =>
    context.showDismissibleSheet<void>(
      semanticLabel: 'Activity',
      style: sheetDemoStyle,
      builder: (_, controller) => _ActivitySheet(controller: controller),
    );

class _ActivitySheet extends StatefulWidget {
  const _ActivitySheet({required this.controller});

  final ScrollController controller;

  @override
  State<_ActivitySheet> createState() => _ActivitySheetState();
}

class _ActivitySheetState extends State<_ActivitySheet> {
  int _refreshes = 0;

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (mounted) setState(() => _refreshes++);
  }

  Widget _list(String name, {bool movesSheet = true}) => ListView.builder(
        key: PageStorageKey(name),
        controller: movesSheet ? widget.controller : null,
        // Null would use the controller of the sheet.
        primary: movesSheet ? null : false,
        physics: movesSheet ? null : const AlwaysScrollableScrollPhysics(),
        itemCount: 30,
        itemBuilder: (context, index) => ListTile(
          leading: CircleAvatar(child: Text(name[0])),
          title: Text('$name ${index + 1}'),
          subtitle: Text(movesSheet ? '$index h ago' : 'Update $_refreshes'),
        ),
      );

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Activity',
        child: DefaultTabController(
          length: 3,
          child: Column(
            children: [
              const TabBar(
                tabs: [
                  Tab(text: 'Likes'),
                  Tab(text: 'Replies'),
                  Tab(text: 'News'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _list('Like'),
                    _list('Reply'),
                    RefreshIndicator(
                      onRefresh: _refresh,
                      child: _list('News', movesSheet: false),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// Slivers with a pinned header, a carousel that scrolls sideways, and a button
/// that stays at the bottom of the screen at every size of the sheet.
void openPlaceSheet(BuildContext context) => context.showDismissibleSheet<void>(
      semanticLabel: 'Place details',
      style: sheetDemoStyle,
      detents: const [
        DismissibleSheetDetent.pixels(420),
        DismissibleSheetDetent.fraction(0.95),
      ],
      builder: (_, controller) => _PlaceSheet(controller: controller),
    );

class _PlaceSheet extends StatelessWidget {
  const _PlaceSheet({required this.controller});

  final ScrollController controller;

  static const _footerHeight = 74.0;

  @override
  Widget build(BuildContext context) {
    final footer = _footerHeight + MediaQuery.paddingOf(context).bottom;
    return SheetDemoTheme(
      child: Material(
        color: Colors.white,
        child: Stack(
          children: [
            _buildContent(context, footer),
            DismissibleSheetVisibleArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  height: footer,
                  color: Colors.white,
                  alignment: Alignment.topCenter,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Directions'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, double footer) => CustomScrollView(
        controller: controller,
        slivers: [
          SliverAppBar(
            pinned: true,
            primary: false,
            automaticallyImplyLeading: false,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            centerTitle: false,
            titleSpacing: 20,
            title: const Text('Botanical garden', style: DemoText.heading),
            actions: [
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 160,
              child: ListView.separated(
                key: const ValueKey('carousel'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: 8,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, index) => _PlacePicture(index: index),
              ),
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 4),
              child: Text('Reviews', style: DemoText.leadMedium),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.only(bottom: footer),
            sliver: SliverList.builder(
              itemCount: 24,
              itemBuilder: (_, index) => ListTile(
                leading: CircleAvatar(child: Text('${5 - index % 2}')),
                title: Text('Review ${index + 1}'),
                subtitle: const Text('Quiet in the morning, bring water.'),
              ),
            ),
          ),
        ],
      );
}

class _PlacePicture extends StatelessWidget {
  const _PlacePicture({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final hue = 90.0 + index * 14;
    return Container(
      width: 210,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            HSLColor.fromAHSL(1, hue, 0.45, 0.62).toColor(),
            HSLColor.fromAHSL(1, hue + 30, 0.5, 0.38).toColor(),
          ],
        ),
      ),
      child: const Icon(Icons.local_florist, color: Colors.white70, size: 44),
    );
  }
}

/// A reversed list starts at its end, and still moves the sheet from its top.
void openChatSheet(BuildContext context) => context.showDismissibleSheet<void>(
      semanticLabel: 'Support chat',
      style: sheetDemoStyle,
      builder: (_, controller) => _ChatSheet(controller: controller),
    );

class _ChatSheet extends StatefulWidget {
  const _ChatSheet({required this.controller});

  final ScrollController controller;

  @override
  State<_ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<_ChatSheet> {
  final _text = TextEditingController();
  final _messages = [
    for (var i = 1; i <= 12; i++) ...[
      (text: 'Question $i', isMine: true),
      (text: 'Here is the answer to question $i.', isMine: false),
    ],
  ];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    setState(() => _messages.add((text: text, isMine: true)));
    _text.clear();
    widget.controller.animateTo(
      0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Support chat',
        footer: TextField(
          controller: _text,
          onSubmitted: (_) => _send(),
          decoration: InputDecoration(
            hintText: 'Message',
            suffixIcon: IconButton(
              tooltip: 'Send',
              onPressed: _send,
              icon: const Icon(Icons.send),
            ),
          ),
        ),
        child: ListView.builder(
          controller: widget.controller,
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          itemCount: _messages.length,
          itemBuilder: (context, index) {
            final (:text, :isMine) = _messages[_messages.length - 1 - index];
            return Align(
              alignment: isMine
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isMine
                      ? accentColor.withValues(alpha: 0.25)
                      : const Color(0xfff3f5f4),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(text, style: DemoText.bodySmall),
              ),
            );
          },
        ),
      );
}

/// A list whose items are dragged themselves, and a slider in the header.
void openQueueSheet(BuildContext context) => context.showDismissibleSheet<void>(
      semanticLabel: 'Up next',
      style: sheetDemoStyle,
      builder: (_, controller) => _QueueSheet(controller: controller),
    );

class _QueueSheet extends StatefulWidget {
  const _QueueSheet({required this.controller});

  final ScrollController controller;

  @override
  State<_QueueSheet> createState() => _QueueSheetState();
}

class _QueueSheetState extends State<_QueueSheet> {
  final _songs = [for (var i = 1; i <= 20; i++) 'Song $i'];
  double _volume = 0.6;

  @override
  Widget build(BuildContext context) => SheetScaffold(
        title: 'Up next',
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(
                    _volume == 0 ? Icons.volume_off : Icons.volume_up,
                    color: Colors.black45,
                  ),
                  Expanded(
                    child: Slider(
                      value: _volume,
                      onChanged: (value) => setState(() => _volume = value),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                scrollController: widget.controller,
                itemCount: _songs.length,
                onReorderItem: (from, to) => setState(
                  () => _songs.insert(to, _songs.removeAt(from)),
                ),
                itemBuilder: (context, index) => ListTile(
                  key: ValueKey(_songs[index]),
                  leading: const Icon(Icons.music_note),
                  title: Text(_songs[index]),
                ),
              ),
            ),
          ],
        ),
      );
}
