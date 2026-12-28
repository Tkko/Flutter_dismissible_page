// Random gestures, pops, keyboards and rotations on sheets with every common
// kind of scrollable. Whatever happens, a sheet has to end at rest or be gone.
import 'dart:math';

import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _frame = Duration(milliseconds: 16);

/// More of them take longer and find more: `--dart-define=seeds=60`.
const _seeds = int.fromEnvironment('seeds', defaultValue: 6);

Widget _tiles(int count, [String name = 'Item']) => Column(
      children: [
        for (var i = 0; i < count; i++)
          SizedBox(height: 50, child: Text('$name $i')),
      ],
    );

final _contents = <String, Widget Function(ScrollController)>{
  'a list': (c) => ListView(controller: c, children: [_tiles(40)]),
  'a list without the controller': (_) => ListView(children: [_tiles(40)]),
  'a list with its own controller': (_) => ListView(
        primary: false,
        children: [_tiles(40)],
      ),
  'a short list': (c) => ListView(
        controller: c,
        shrinkWrap: true,
        children: [_tiles(3)],
      ),
  'slivers': (c) => CustomScrollView(
        controller: c,
        shrinkWrap: true,
        slivers: [
          const SliverAppBar(pinned: true, automaticallyImplyLeading: false),
          SliverList.builder(
            itemCount: 40,
            itemBuilder: (_, i) => SizedBox(height: 50, child: Text('Item $i')),
          ),
        ],
      ),
  'pages of lists': (_) => PageView(
        children: [
          for (var page = 0; page < 3; page++)
            ListView(children: [_tiles(40, 'Page $page')]),
        ],
      ),
  'a carousel in a list': (c) => ListView(
        controller: c,
        children: [
          SizedBox(
            height: 120,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < 20; i++)
                  SizedBox(width: 90, child: Text('Card $i')),
              ],
            ),
          ),
          _tiles(30),
        ],
      ),
  'a list in a list': (c) => ListView(
        controller: c,
        children: [
          SizedBox(
            height: 200,
            child: ListView(primary: false, children: [_tiles(20, 'Inner')]),
          ),
          _tiles(30),
        ],
      ),
  'a header, a field and a list': (c) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TextField(maxLines: 3),
          Flexible(
            child: ListView(
              controller: c,
              shrinkWrap: true,
              children: [_tiles(40)],
            ),
          ),
        ],
      ),
  'a reorderable list': (c) => ReorderableListView(
        scrollController: c,
        onReorderItem: (_, __) {},
        children: [
          for (var i = 0; i < 30; i++)
            SizedBox(key: ValueKey(i), height: 50, child: Text('Item $i')),
        ],
      ),
  'nested scrolling': (_) => NestedScrollView(
        headerSliverBuilder: (_, __) => [
          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ],
        body: ListView(children: [_tiles(40)]),
      ),
};

const _detents = <String, List<DismissibleSheetDetent>?>{
  'its content': null,
  'detents': [
    DismissibleSheetDetent.pixels(200),
    DismissibleSheetDetent.fraction(0.6),
    DismissibleSheetDetent.fraction(0.9),
  ],
  'a full page': [
    DismissibleSheetDetent.fraction(0.4),
    DismissibleSheetDetent.fullPage(),
  ],
};

void main() {
  for (final MapEntry(key: name, value: content) in _contents.entries) {
    for (final MapEntry(key: size, value: detents) in _detents.entries) {
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        testWidgets(
          '$name survives anything, sized by $size',
          (tester) async {
            tester.view
              ..devicePixelRatio = 1
              ..physicalSize = const Size(400, 800)
              ..viewPadding = const FakeViewPadding(top: 40, bottom: 34)
              ..padding = const FakeViewPadding(top: 40, bottom: 34);
            addTearDown(tester.view.reset);
            final navigator = GlobalKey<NavigatorState>();
            await tester.pumpWidget(
              MaterialApp(
                navigatorKey: navigator,
                home: const Scaffold(body: Text('Home')),
              ),
            );

            for (var seed = 0; seed < _seeds; seed++) {
              final random = Random(seed);
              final log = <String>[];
              await _attack(
                tester,
                navigator,
                random,
                log,
                content,
                detents,
              );
              final reason = 'seed $seed: ${log.join(', ')}';
              expect(tester.takeException(), isNull, reason: reason);
              _expectRest(tester, navigator, detents, reason);

              // Whatever is left still closes.
              navigator.currentState!.popUntil((route) => route.isFirst);
              await tester.pumpAndSettle();
              expect(find.byKey(_sheet), findsNothing, reason: reason);
              expect(tester.takeException(), isNull, reason: reason);
            }
          },
          variant: TargetPlatformVariant.only(platform),
        );
      }
    }
  }
}

Future<void> _attack(
  WidgetTester tester,
  GlobalKey<NavigatorState> navigator,
  Random random,
  List<String> log,
  Widget Function(ScrollController) content,
  List<DismissibleSheetDetent>? detents,
) async {
  void keyboard(double height) => tester.view
    ..viewInsets = FakeViewPadding(bottom: height)
    ..padding = FakeViewPadding(top: 40, bottom: max(0, 34 - height));

  final home = tester.element(find.text('Home', skipOffstage: false));
  home.showDismissibleSheet<void>(
    detents: detents,
    builder: (_, controller) => Material(
      key: _sheet,
      child: content(controller),
    ),
  );
  await tester.pump();
  await tester.pump(Duration(milliseconds: random.nextInt(400)));

  final fingers = <TestGesture>[];
  for (var step = 0; step < 14; step++) {
    if (find.byKey(_sheet).evaluate().isEmpty) break;
    switch (random.nextInt(10)) {
      case 0 || 1 || 2:
        final at = Offset(
          40.0 + random.nextInt(320),
          150.0 + random.nextInt(600),
        );
        log.add('touch $at');
        fingers.add(
          await tester.startGesture(at, pointer: 100 + log.length),
        );
      case 3 || 4 || 5 when fingers.isNotEmpty:
        final finger = fingers[random.nextInt(fingers.length)];
        final by = Offset(
          random.nextInt(5) == 0 ? random.nextInt(40) - 20.0 : 0,
          random.nextInt(80) - 35.0,
        );
        log.add('move by $by');
        for (var i = 0; i < 6; i++) {
          await finger.moveBy(by);
          await tester.pump(_frame);
        }
      case 6 when fingers.isNotEmpty:
        final finger = fingers.removeAt(random.nextInt(fingers.length));
        if (random.nextInt(4) == 0) {
          log.add('cancel');
          await finger.cancel();
        } else {
          log.add('lift');
          await finger.up();
        }
      case 7:
        final isWide = tester.view.physicalSize.width > 400;
        final height = random.nextBool() ? (isWide ? 150.0 : 300.0) : 0.0;
        log.add('keyboard $height');
        keyboard(height);
      case 8:
        final wide = random.nextInt(3) == 0;
        log.add(wide ? 'landscape' : 'portrait');
        keyboard(0);
        tester.view.physicalSize =
            wide ? const Size(800, 400) : const Size(400, 800);
      case 9 when random.nextInt(4) == 0:
        log.add('back');
        navigator.currentState!.maybePop();
    }
    await tester.pump(Duration(milliseconds: random.nextInt(120)));
    final exception = tester.takeException();
    expect(exception, isNull, reason: log.join(', '));
  }
  for (final finger in fingers) {
    await finger.up();
  }
  keyboard(0);
  tester.view.physicalSize = const Size(400, 800);
  await tester.pumpAndSettle();
}

void _expectRest(
  WidgetTester tester,
  GlobalKey<NavigatorState> navigator,
  List<DismissibleSheetDetent>? detents,
  String reason,
) {
  final sheet = find.byKey(_sheet);
  if (sheet.evaluate().isEmpty) {
    expect(navigator.currentState!.canPop(), isFalse, reason: reason);
    expect(find.text('Home').hitTestable(), findsOneWidget, reason: reason);
    return;
  }
  final rect = tester.getRect(sheet);
  final tops = detents == null
      ? [800 - rect.height]
      : detents.contains(const DismissibleSheetDetent.fullPage())
          ? const [480.0, 0.0]
          : const [600.0, 320.0, 80.0];
  expect(
    tops.any((top) => (rect.top - top).abs() < 0.5),
    isTrue,
    reason: 'at ${rect.top}, $reason',
  );
}
