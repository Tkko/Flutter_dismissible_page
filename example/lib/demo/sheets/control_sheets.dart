import 'dart:async';

import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/demo.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/theme/demo_text.dart';
import 'package:material_ui/material_ui.dart';

/// A page with a player that stays on top of it.
void openPlayerPage(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const PlayerPage()));

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  static const _barHeight = 72.0;
  static const _full = DismissibleSheetDetent.fullPage();

  final _sheet = DismissibleSheetController();
  int _song = 1;

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barHeight = _barHeight + MediaQuery.paddingOf(context).bottom;
    final mini = DismissibleSheetDetent.pixels(barHeight);
    return SheetDemoTheme(
      child: Material(
        child: Stack(
          children: [
            Scaffold(
              appBar: AppBar(
                title: const Text('Songs', style: DemoText.heading),
              ),
              body: ListView.builder(
                padding: EdgeInsets.only(bottom: barHeight),
                itemCount: 30,
                itemBuilder: (context, index) => ListTile(
                  leading: const Icon(Icons.music_note),
                  title: Text('Song ${index + 1}'),
                  onTap: () => setState(() => _song = index + 1),
                ),
              ),
            ),
            DismissibleSheet(
              sheetController: _sheet,
              collapseOnBack: true,
              semanticLabel: 'Player',
              detents: [mini, _full],
              builder: (context, controller) => _Player(
                song: _song,
                controller: controller,
                sheet: _sheet,
                barHeight: barHeight,
                onExpand: () => _sheet.animateTo(_full),
                onCollapse: () => _sheet.animateTo(mini),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Player extends StatelessWidget {
  const _Player({
    required this.song,
    required this.controller,
    required this.sheet,
    required this.barHeight,
    required this.onExpand,
    required this.onCollapse,
  });

  final int song;
  final ScrollController controller;
  final DismissibleSheetController sheet;
  final double barHeight;
  final VoidCallback onExpand;
  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xff10251a),
        child: LayoutBuilder(
          builder: (context, constraints) => ListenableBuilder(
            listenable: sheet,
            builder: (context, _) {
              final room = constraints.maxHeight - barHeight;
              final openness = room <= 0
                  ? 1.0
                  : ((sheet.extent - barHeight) / room).clamp(0.0, 1.0);
              return Stack(
                children: [
                  _layer(
                    opacity: openness,
                    child: _FullPlayer(
                      song: song,
                      controller: controller,
                      onCollapse: onCollapse,
                    ),
                  ),
                  if (openness < 1)
                    _layer(
                      opacity: 1 - openness * 3,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: _MiniPlayer(song: song, onTap: onExpand),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );

  Widget _layer({required double opacity, required Widget child}) =>
      Positioned.fill(
        child: IgnorePointer(
          ignoring: opacity < 0.5,
          child: ExcludeSemantics(
            excluding: opacity < 0.5,
            child: Opacity(opacity: opacity.clamp(0.0, 1.0), child: child),
          ),
        ),
      );
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.song, required this.onTap});

  final int song;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: SizedBox(
          height: _PlayerPageState._barHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const _Cover(size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Playing song $song',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DemoText.bodyStrong.copyWith(color: Colors.white),
                  ),
                ),
                const Icon(Icons.keyboard_arrow_up, color: Colors.white70),
              ],
            ),
          ),
        ),
      );
}

class _FullPlayer extends StatelessWidget {
  const _FullPlayer({
    required this.song,
    required this.controller,
    required this.onCollapse,
  });

  final int song;
  final ScrollController controller;
  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                tooltip: 'Collapse',
                onPressed: onCollapse,
                color: Colors.white,
                icon: const Icon(Icons.keyboard_arrow_down),
              ),
            ),
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
                children: [
                  const Center(child: _Cover(size: 220)),
                  const SizedBox(height: 24),
                  Text(
                    'Song $song',
                    textAlign: TextAlign.center,
                    style: DemoText.titleLarge.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 24),
                  for (var line = 1; line <= 24; line++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Line $line of the lyrics',
                        style:
                            DemoText.leadMedium.copyWith(color: Colors.white70),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _Cover extends StatelessWidget {
  const _Cover({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size / 6),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [accentColor, Color(0xff00646e)],
          ),
        ),
        child: Icon(Icons.graphic_eq, color: Colors.white, size: size / 2),
      );
}

/// Stays open until its work is done. A swipe, a tap outside and back are told
/// that it is not.
Future<void> openUploadSheet(BuildContext context) async {
  final isDone = await context.showDismissibleSheet<bool>(
    semanticLabel: 'Upload',
    style: sheetDemoStyle,
    builder: (_, __) => const _UploadSheet(),
  );
  if (!(isDone ?? false) || !context.mounted) return;
  showSheetResult(context, '12 photos uploaded');
}

class _UploadSheet extends StatefulWidget {
  const _UploadSheet();

  @override
  State<_UploadSheet> createState() => _UploadSheetState();
}

class _UploadSheetState extends State<_UploadSheet>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..forward();
  bool _wasRefused = false;

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _progress,
        builder: (context, _) {
          final isDone = _progress.isCompleted;
          return PopScope(
            canPop: isDone,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) setState(() => _wasRefused = true);
            },
            child: SheetScaffold(
              title: isDone ? 'All done' : 'Uploading 12 photos',
              closeTooltip: null,
              footer: FilledButton(
                onPressed:
                    isDone ? () => Navigator.of(context).pop(true) : null,
                child: Text(isDone ? 'Done' : 'Please wait'),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(value: _progress.value),
                    const SizedBox(height: 12),
                    Text(
                      _wasRefused && !isDone
                          ? 'The sheet closes when the upload is done'
                          : '${(_progress.value * 12).floor()} of 12',
                      style: DemoText.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}
