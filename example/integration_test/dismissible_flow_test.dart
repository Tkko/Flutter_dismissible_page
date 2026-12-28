import 'package:dismissible_page/dismissible_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('DismissiblePage E2E Integration Tests', () {
    testWidgets('Full flow: navigate, drag list at top to dismiss, route pops',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () {
                      context.pushTransparentRoute(
                        Scaffold(
                          body: DismissiblePage.builder(
                            onDismissed: () => Navigator.of(context).pop(),
                            builder: (context, controller) => ListView.builder(
                              controller: controller,
                              itemCount: 40,
                              itemBuilder: (ctx, i) => ListTile(
                                title: Text('List Item $i'),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Page'),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // 1. Open the page
      await tester.tap(find.text('Open Page'));
      await tester.pumpAndSettle();

      expect(find.text('List Item 0'), findsOneWidget);

      // 2. Drag down by 300px to trigger dismiss threshold
      await tester.drag(find.text('List Item 0'), const Offset(0, 300));
      await tester.pumpAndSettle();

      // 3. Verify route was popped and we are back to main screen
      expect(find.text('List Item 0'), findsNothing);
      expect(find.text('Open Page'), findsOneWidget);
    });

    testWidgets(
        'Full flow: mid-scroll cannot dismiss, but top scrolls back and dismisses',
        (tester) async {
      late DismissiblePageScrollController scrollController;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () {
                      context.pushTransparentRoute(
                        Scaffold(
                          body: DismissiblePage.builder(
                            onDismissed: () => Navigator.of(context).pop(),
                            builder: (context, controller) {
                              scrollController = controller;
                              return ListView.builder(
                                controller: controller,
                                itemCount: 60,
                                itemBuilder: (ctx, i) => ListTile(
                                  title: Text('Scroll Item $i'),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Scroll Page'),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Scroll Page'));
      await tester.pumpAndSettle();

      // 1. Scroll list down (finger drags UP) by 400px
      await tester.drag(find.text('Scroll Item 0'), const Offset(0, -400));
      await tester.pumpAndSettle();

      expect(scrollController.offset, greaterThan(200));

      // 2. Dragging down while mid-list should scroll list up, NOT dismiss page
      await tester.drag(find.byType(ListView), const Offset(0, 100));
      await tester.pumpAndSettle();

      // Still on page
      expect(find.byType(DismissiblePage), findsOneWidget);

      // 3. Scroll all the way back to top (offset == 0)
      scrollController.jumpTo(0);
      await tester.pumpAndSettle();
      expect(scrollController.offset, 0);

      // 4. Now drag down at top: dismisses page!
      await tester.fling(
        find.text('Scroll Item 0'),
        const Offset(0, 450),
        1000,
      );
      await tester.pumpAndSettle();

      // Route popped
      expect(find.text('Open Scroll Page'), findsOneWidget);
      expect(find.byType(DismissiblePage), findsNothing);
    });

    testWidgets('Full flow: Slivers and CustomScrollView dismiss cleanly',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () {
                      context.pushTransparentRoute(
                        Scaffold(
                          body: DismissiblePage.builder(
                            onDismissed: () => Navigator.of(context).pop(),
                            builder: (context, controller) => CustomScrollView(
                              controller: controller,
                              slivers: [
                                const SliverAppBar(
                                  title: Text('Sliver Header'),
                                  floating: true,
                                ),
                                SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (ctx, i) =>
                                        ListTile(title: Text('Sliver Row $i')),
                                    childCount: 40,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Sliver Page'),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Sliver Page'));
      await tester.pumpAndSettle();

      expect(find.text('Sliver Header'), findsOneWidget);

      // Drag down from header
      await tester.drag(find.text('Sliver Header'), const Offset(0, 350));
      await tester.pumpAndSettle();

      // Route popped
      expect(find.text('Open Sliver Page'), findsOneWidget);
      expect(find.byType(DismissiblePage), findsNothing);
    });

    testWidgets('Full flow: PageView edge dismiss and paging', (tester) async {
      final pageController = PageController();
      addTearDown(pageController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () {
                      context.pushTransparentRoute(
                        Scaffold(
                          body: DismissiblePage(
                            direction:
                                DismissiblePageDismissDirection.horizontal,
                            onDismissed: () => Navigator.of(context).pop(),
                            child: PageView(
                              controller: pageController,
                              // PageView owns its controller; clamping keeps
                              // edge overscroll stable for notification-based
                              // dismissal coordination across platforms.
                              physics: const ClampingScrollPhysics(),
                              children: const [
                                Center(child: Text('Card 0')),
                                Center(child: Text('Card 1')),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('Open PageView'),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open PageView'));
      await tester.pumpAndSettle();

      // Drags scale with the screen: past half of it, the page turns without
      // speed, which depends on how evenly the device draws.
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;

      // 1. Swipe left to next page
      await tester.drag(find.byType(PageView), Offset(-width * 0.7, 0));
      await tester.pumpAndSettle();
      expect(find.text('Card 1'), findsOneWidget);

      // 2. Swipe right back to page 0
      await tester.drag(find.byType(PageView), Offset(width * 0.7, 0));
      await tester.pumpAndSettle();
      expect(find.text('Card 0'), findsOneWidget);

      // 3. At page 0, drag right past start: triggers route dismiss!
      await tester.drag(find.text('Card 0'), Offset(width * 0.45, 0));
      await tester.pumpAndSettle();

      // Route popped!
      expect(find.text('Open PageView'), findsOneWidget);
      expect(find.byType(DismissiblePage), findsNothing);
    });
  });

  group('Sheet E2E Integration Tests', () {
    Widget app(void Function(BuildContext context) onOpen) => MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => onOpen(context),
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        );

    Widget list(ScrollController controller) => Material(
          child: ListView.builder(
            controller: controller,
            itemCount: 60,
            itemBuilder: (_, i) => ListTile(title: Text('Sheet Item $i')),
          ),
        );

    testWidgets('Full flow: a list in a sheet scrolls, then closes the sheet',
        (tester) async {
      late ScrollController scrollController;
      var closed = false;

      await tester.pumpWidget(
        app((context) async {
          await context.showDismissibleSheet<void>(
            builder: (_, controller) {
              scrollController = controller;
              return list(controller);
            },
          );
          closed = true;
        }),
      );
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Sheet Item 0'), findsOneWidget);

      // 1. The list scrolls, and a drag back in it keeps the sheet open
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(scrollController.offset, greaterThan(100));

      await tester.drag(find.byType(ListView), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(closed, isFalse);

      // 2. At the top, a drag down closes the sheet
      scrollController.jumpTo(0);
      await tester.pumpAndSettle();
      final height = tester.getSize(find.byType(ListView)).height;
      await tester.drag(find.byType(ListView), Offset(0, height * 0.6));
      await tester.pumpAndSettle();

      expect(closed, isTrue);
      expect(find.byType(ListView), findsNothing);
      expect(find.text('Open Sheet'), findsOneWidget);
    });

    testWidgets('Full flow: a sheet moves between its snap points and closes',
        (tester) async {
      const small = DismissibleSheetDetent.fraction(0.4);
      const large = DismissibleSheetDetent.fraction(0.8);
      final sheet = DismissibleSheetController();
      addTearDown(sheet.dispose);

      await tester.pumpWidget(
        app(
          (context) => context.showDismissibleSheet<void>(
            sheetController: sheet,
            detents: const [small, large],
            builder: (_, controller) => list(controller),
          ),
        ),
      );
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      expect(sheet.detent, small);

      // 1. A flick up opens it, before its list scrolls
      await tester.fling(
        find.text('Sheet Item 0'),
        const Offset(0, -100),
        1000,
      );
      await tester.pumpAndSettle();
      expect(sheet.detent, large);

      // 2. A flick down makes it small again, and another one closes it
      await tester.fling(
        find.text('Sheet Item 0'),
        const Offset(0, 100),
        1000,
      );
      await tester.pumpAndSettle();
      expect(sheet.detent, small);

      await tester.fling(
        find.text('Sheet Item 0'),
        const Offset(0, 100),
        1000,
      );
      await tester.pumpAndSettle();
      expect(sheet.isAttached, isFalse);
      expect(find.byType(ListView), findsNothing);
    });

    testWidgets('Full flow: a sheet closes from its button and its barrier',
        (tester) async {
      final results = <String?>[];

      await tester.pumpWidget(
        app((context) async {
          results.add(
            await context.showDismissibleSheet<String>(
              builder: (_, __) => Material(
                child: SizedBox(
                  height: 200,
                  child: Center(
                    child: Builder(
                      builder: (context) => ElevatedButton(
                        onPressed: () => context.closeDismissibleSheet('done'),
                        child: const Text('Close Sheet'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      );

      // 1. The button closes the sheet with a result
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close Sheet'));
      await tester.pumpAndSettle();
      expect(results, ['done']);

      // 2. A tap on the barrier closes it without one
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      await tester.tapAt(Offset(width / 2, 100));
      await tester.pumpAndSettle();
      expect(results, ['done', null]);
      expect(find.text('Close Sheet'), findsNothing);
    });
  });
}
