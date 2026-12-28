import 'package:dismissible_page/dismissible_page.dart';
import 'package:dismissible_page_example/demo/demo.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_scaffold.dart';
import 'package:dismissible_page_example/demo/sheets/sheet_use_cases.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _phone = Size(390, 844);

/// The demo app with a page that opens a sheet, on a phone with a status bar
/// and a home indicator.
Future<void> pumpHost(
  WidgetTester tester,
  void Function(BuildContext context) open, {
  Size size = _phone,
  double textScale = 1,
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = size.height > size.width
        ? const FakeViewPadding(top: 47, bottom: 34)
        : const FakeViewPadding(left: 47, right: 47, bottom: 21)
    ..viewPadding = size.height > size.width
        ? const FakeViewPadding(top: 47, bottom: 34)
        : const FakeViewPadding(left: 47, right: 47, bottom: 21);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: Directionality(textDirection: direction, child: child!),
      ),
      home: ScrollConfiguration(
        behavior: const DemoScrollBehavior(),
        child: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => open(context),
                child: const Text('Open it'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> openCase(
  WidgetTester tester,
  String title, {
  Size size = _phone,
  double textScale = 1,
  TextDirection direction = TextDirection.ltr,
}) async {
  final useCase = sheetUseCases.singleWhere((it) => it.title == title);
  await pumpHost(
    tester,
    useCase.open,
    size: size,
    textScale: textScale,
    direction: direction,
  );
  await tester.tap(find.text('Open it'));
  await tester.pumpAndSettle();
}

/// Shows or hides the keyboard like a phone does: over some frames, and on top
/// of the home indicator.
Future<void> setKeyboard(WidgetTester tester, double height) async {
  final from = tester.view.viewInsets.bottom;
  final bottom = tester.view.viewPadding.bottom;
  for (var i = 1; i <= 10; i++) {
    final inset = from + (height - from) * i / 10;
    tester.view
      ..viewInsets = FakeViewPadding(bottom: inset)
      ..padding = FakeViewPadding(
        left: tester.view.viewPadding.left,
        right: tester.view.viewPadding.right,
        top: tester.view.viewPadding.top,
        bottom: (bottom - inset).clamp(0, bottom),
      );
    await tester.pump(const Duration(milliseconds: 25));
  }
  await tester.pumpAndSettle();
}

/// Drags in small steps, holds, and lets go, so that there is no fling.
Future<void> slowDrag(WidgetTester tester, Offset from, Offset delta) async {
  final gesture = await tester.startGesture(from);
  for (var i = 0; i < 20; i++) {
    await gesture.moveBy(delta / 20);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 200));
  await gesture.up();
  await tester.pumpAndSettle();
}

Future<void> back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

double topOf(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder).dy;

Finder get surface => find.byType(SheetScaffold);

/// Whether the page that opened the sheet is all there is again.
void expectClosed(WidgetTester tester) {
  expect(find.byType(SheetDemoTheme), findsNothing);
  expect(find.text('Open it').hitTestable(), findsOneWidget);
}

void main() {
  group('opens and closes', () {
    const conditions = [
      ('on a phone', _phone, 1.0, TextDirection.ltr),
      ('in landscape', Size(844, 390), 1.0, TextDirection.ltr),
      ('with large text', _phone, 2.0, TextDirection.ltr),
      ('from right to left', _phone, 1.0, TextDirection.rtl),
      ('on a tablet', Size(1024, 1366), 1.0, TextDirection.ltr),
      ('in landscape with large text', Size(844, 390), 2.0, TextDirection.ltr),
    ];
    for (final useCase in sheetUseCases) {
      for (final (name, size, textScale, direction) in conditions) {
        testWidgets('${useCase.title}, $name', (tester) async {
          await openCase(
            tester,
            useCase.title,
            size: size,
            textScale: textScale,
            direction: direction,
          );
          expect(find.byType(SheetDemoTheme), findsWidgets);
          expect(find.text('Open it').hitTestable(), findsNothing);

          final field = find.byType(TextField);
          if (field.evaluate().isNotEmpty) {
            await tester.tap(field.first);
            await setKeyboard(tester, size == _phone ? 336 : 200);
            // A tall field scrolls, so only its start has to fit.
            expect(
              topOf(tester, field.first),
              lessThan(size.height - (size == _phone ? 336 : 200) - 24),
            );
            await setKeyboard(tester, 0);
          }

          await back(tester);
          expectClosed(tester);
        });
      }
    }
  });

  group('New address', () {
    testWidgets('keeps the field with the focus above the button',
        (tester) async {
      await openCase(tester, 'New address');
      await tester.tap(find.byType(TextField).first);
      await setKeyboard(tester, 336);
      for (var i = 0; i < 6; i++) {
        final field = tester.getRect(find.byType(TextField).at(i));
        final button = tester.getRect(find.byType(FilledButton));
        expect(
          tester
              .state<EditableTextState>(find.byType(EditableText).at(i))
              .widget
              .focusNode
              .hasFocus,
          isTrue,
          reason: 'field $i',
        );
        expect(field.bottom, lessThanOrEqualTo(button.top), reason: '$i');
        expect(button.bottom, lessThanOrEqualTo(844 - 336));
        expect(topOf(tester, surface), greaterThanOrEqualTo(47));
        expect(
          field.top,
          greaterThanOrEqualTo(topOf(tester, find.byType(Form))),
          reason: '$i',
        );
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('shows what is missing, and returns the city', (tester) async {
      await openCase(tester, 'New address');
      await tester.tap(find.text('Save address'));
      await tester.pumpAndSettle();
      expect(find.text('Please fill this in'), findsNWidgets(5));
      expect(tester.getBottomLeft(surface).dy, 844);

      for (var i = 0; i < 5; i++) {
        await tester.enterText(find.byType(TextField).at(i), 'Tbilisi');
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save address'));
      await tester.pumpAndSettle();
      expect(find.byType(SheetScaffold), findsNothing);
      expect(find.text('Address in Tbilisi saved'), findsOneWidget);
    });

    testWidgets('a drag closes the keyboard, and a longer one the sheet',
        (tester) async {
      await openCase(tester, 'New address');
      await tester.tap(find.byType(TextField).first);
      await setKeyboard(tester, 336);
      expect(tester.testTextInput.isVisible, isTrue);
      final top = topOf(tester, surface);
      await slowDrag(
        tester,
        tester.getCenter(find.text('New address')),
        const Offset(0, 60),
      );
      expect(tester.testTextInput.isVisible, isFalse);
      expect(topOf(tester, surface), moreOrLessEquals(top));
      await setKeyboard(tester, 0);
      await slowDrag(
        tester,
        tester.getCenter(find.text('New address')),
        const Offset(0, 400),
      );
      expectClosed(tester);
    });

    testWidgets('can be filled in with the keyboard in landscape',
        (tester) async {
      await openCase(tester, 'New address', size: const Size(844, 390));
      await tester.tap(find.byType(TextField).first);
      await setKeyboard(tester, 200);
      final field = tester.getRect(find.byType(TextField).first);
      final button = tester.getRect(find.byType(FilledButton));
      expect(field.bottom, lessThanOrEqualTo(button.top));
      expect(button.bottom, lessThanOrEqualTo(190));
    });
  });

  group('Unsaved note', () {
    final ways = <String, Future<void> Function(WidgetTester)>{
      'a swipe': (tester) => tester.fling(
            find.text('New note'),
            const Offset(0, 300),
            2000,
          ),
      'a slow pull': (tester) => slowDrag(
            tester,
            tester.getCenter(find.text('New note')),
            const Offset(0, 300),
          ),
      'a tap outside': (tester) => tester.tapAt(const Offset(195, 60)),
      'back': (tester) => tester.binding.handlePopRoute(),
      'the close button': (tester) => tester.tap(find.byTooltip('Close')),
    };
    for (final MapEntry(key: name, value: leave) in ways.entries) {
      testWidgets('$name asks first, with the keyboard open', (tester) async {
        await openCase(tester, 'Unsaved note');
        await tester.tap(find.byType(TextField));
        await setKeyboard(tester, 336);
        await tester.enterText(find.byType(TextField), 'Buy milk');
        await tester.pumpAndSettle();
        final top = topOf(tester, surface);

        await leave(tester);
        await tester.pumpAndSettle();
        expect(find.text('Discard this note?'), findsOneWidget);
        await tester.tap(find.text('Keep writing'));
        await tester.pumpAndSettle();
        expect(topOf(tester, surface), moreOrLessEquals(top));
        expect(find.text('Buy milk'), findsOneWidget);

        await leave(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        expectClosed(tester);
        expect(find.text('Note saved'), findsNothing);
      });

      testWidgets('$name closes an empty one', (tester) async {
        await openCase(tester, 'Unsaved note');
        await leave(tester);
        await tester.pumpAndSettle();
        expectClosed(tester);
      });
    }

    testWidgets('grows with the text, and keeps its end in sight',
        (tester) async {
      await openCase(tester, 'Unsaved note');
      await tester.tap(find.byType(TextField));
      await setKeyboard(tester, 336);
      final top = topOf(tester, surface);
      await tester.enterText(
        find.byType(TextField),
        [for (var i = 0; i < 30; i++) 'Line $i'].join('\n'),
      );
      await tester.pumpAndSettle();
      expect(topOf(tester, surface), lessThan(top - 50));
      expect(topOf(tester, surface), greaterThanOrEqualTo(47));
      expect(
        tester.getBottomLeft(find.byType(FilledButton)).dy,
        lessThanOrEqualTo(844 - 336),
      );
      final editable =
          tester.state<EditableTextState>(find.byType(EditableText));
      final caret = editable.renderEditable.localToGlobal(
        editable.renderEditable
            .getLocalRectForCaret(editable.textEditingValue.selection.extent)
            .bottomLeft,
      );
      expect(
        caret.dy,
        lessThanOrEqualTo(topOf(tester, find.byType(FilledButton))),
      );
    });

    testWidgets('a pull on its text field moves the sheet', (tester) async {
      await openCase(tester, 'Unsaved note');
      await slowDrag(
        tester,
        tester.getCenter(find.byType(TextField)),
        const Offset(0, 250),
      );
      expectClosed(tester);
    });

    testWidgets('a swipe asks only once while the sheet comes back',
        (tester) async {
      await openCase(tester, 'Unsaved note');
      await tester.enterText(find.byType(TextField), 'Buy milk');
      await tester.pumpAndSettle();
      final title = find.text('New note');
      await tester.fling(title, const Offset(0, 200), 2000);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.fling(
        title,
        const Offset(0, 200),
        2000,
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(find.text('Discard this note?'), findsOneWidget);
    });
  });

  group('Sign here', () {
    testWidgets('draws downwards without moving', (tester) async {
      await openCase(tester, 'Sign here');
      final top = topOf(tester, surface);
      final gesture = await tester
          .startGesture(tester.getCenter(find.text('Draw with your finger')));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(1, 9));
        await tester.pump(const Duration(milliseconds: 16));
        expect(topOf(tester, surface), top);
      }
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use signature'));
      await tester.pumpAndSettle();
      expect(find.text('Signed with one stroke'), findsOneWidget);
    });

    testWidgets('closes with its header', (tester) async {
      await openCase(tester, 'Sign here');
      await tester.fling(find.text('Sign here'), const Offset(0, 200), 1500);
      await tester.pumpAndSettle();
      expectClosed(tester);
    });
  });

  group('Set a timer', () {
    testWidgets('a wheel turns without moving the sheet', (tester) async {
      await openCase(tester, 'Set a timer');
      final top = topOf(tester, surface);
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('5 min')));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, 14));
        await tester.pump(const Duration(milliseconds: 16));
        expect(topOf(tester, surface), top);
      }
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pumpAndSettle();
      await slowDrag(
        tester,
        tester.getCenter(find.text('0 h')),
        const Offset(0, -110),
      );
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.text('Timer set for 2 h 2 min'), findsOneWidget);
    });

    testWidgets('a wheel at its start does not take the sheet along',
        (tester) async {
      await openCase(tester, 'Set a timer');
      await tester.fling(find.text('0 h'), const Offset(0, 200), 3000);
      await tester.pumpAndSettle();
      expect(surface, findsOneWidget);
    });
  });

  group('Invite people', () {
    testWidgets('keeps the search in place without results', (tester) async {
      await openCase(tester, 'Invite people');
      await tester.drag(find.text('Hugo Laurent'), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await setKeyboard(tester, 336);
      final field = tester.getRect(find.byType(TextField));
      for (final (query, count) in [('n', 1), ('nino', 1), ('nino x', 0)]) {
        await tester.enterText(find.byType(TextField), query);
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(TextField)), field);
        expect(
          find.byType(CheckboxListTile),
          count == 0 ? findsNothing : findsAtLeastNWidgets(count),
        );
      }
      expect(find.text('Nobody called “nino x”'), findsOneWidget);

      // Nothing is left to scroll, so a pull moves the sheet.
      await slowDrag(
        tester,
        tester.getCenter(find.textContaining('Nobody')),
        const Offset(0, 300),
      );
      expect(surface, findsNothing);
    });

    testWidgets('returns everyone that was picked, also when filtered',
        (tester) async {
      await openCase(tester, 'Invite people');
      await tester.tap(find.text('Bruno Costa'));
      await tester.tap(find.byType(TextField));
      await setKeyboard(tester, 336);
      await tester.enterText(find.byType(TextField), 'yuki');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yuki Tanaka'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Invite 2'));
      await tester.pumpAndSettle();
      expect(find.text('Invited Bruno Costa, Yuki Tanaka'), findsOneWidget);
    });
  });

  group('Filters', () {
    for (final direction in TextDirection.values) {
      final out = direction == TextDirection.ltr ? 1.0 : -1.0;
      testWidgets('sliders slide without the sheet, $direction',
          (tester) async {
        await openCase(tester, 'Filters', direction: direction);
        final label = find.textContaining('Within');
        final at = tester.getCenter(label);
        final slider = tester.getRect(find.byType(Slider));
        final gesture = await tester.startGesture(slider.center);
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(Offset(8 * out, 0));
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.getCenter(label).dy, at.dy);
        }
        await gesture.up();
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.byType(Slider)), slider.topLeft);
        expect(find.text('Within 5 km'), findsNothing);
      });

      testWidgets('scrolls in landscape, and still leaves, $direction',
          (tester) async {
        await openCase(
          tester,
          'Filters',
          size: const Size(844, 390),
          textScale: 2,
          direction: direction,
        );
        await tester.drag(find.text('Filters'), const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(find.text('Show results').hitTestable(), findsOneWidget);
        await tester.fling(
          find.text('Open now'),
          Offset(200 * out, 0),
          1500,
        );
        await tester.pumpAndSettle();
        expectClosed(tester);
      });

      testWidgets('leaves sideways, $direction', (tester) async {
        await openCase(tester, 'Filters', direction: direction);
        await slowDrag(
          tester,
          tester.getCenter(find.text('Filters')),
          Offset(200 * out, 0),
        );
        expectClosed(tester);
      });
    }
  });

  group('Nearby stops', () {
    Future<void> openLoading(WidgetTester tester) async {
      await pumpHost(
        tester,
        sheetUseCases.singleWhere((it) => it.title == 'Nearby stops').open,
      );
      await tester.tap(find.text('Open it'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    }

    testWidgets('grows from an error to a list, which then moves it',
        (tester) async {
      await openCase(tester, 'Nearby stops');
      expect(find.text('You seem to be offline'), findsOneWidget);
      final small = topOf(tester, surface);
      expect(tester.getBottomLeft(surface).dy, 844);
      expect(small, greaterThan(500));

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      final large = topOf(tester, surface);
      expect(large, moreOrLessEquals(844 * 0.1, epsilon: 1));

      await tester.drag(find.text('Stop 3'), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(topOf(tester, surface), large);
      await tester.drag(find.text('Stop 8'), const Offset(0, 1000));
      await tester.pumpAndSettle();
      expect(topOf(tester, surface), large, reason: 'it only scrolled back');
      await slowDrag(
        tester,
        tester.getCenter(find.text('Stop 3')),
        const Offset(0, 400),
      );
      expectClosed(tester);
    });

    testWidgets('stays under the finger when it is loaded during a drag',
        (tester) async {
      await openLoading(tester);
      final gesture = await tester
          .startGesture(tester.getCenter(find.text('Nearby stops')));
      await gesture.moveBy(const Offset(0, 20));
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump(const Duration(milliseconds: 16));
      final bottom = tester.getBottomLeft(surface).dy;
      expect(bottom, greaterThan(844 + 30));
      await tester.pump(const Duration(seconds: 1));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          tester.getBottomLeft(surface).dy,
          moreOrLessEquals(bottom, epsilon: 1),
        );
      }
      await gesture.moveBy(const Offset(0, -80));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(surface).dy, 844);
    });

    testWidgets('can go while it loads', (tester) async {
      await openLoading(tester);
      await tester.tapAt(const Offset(195, 100));
      await tester.pumpAndSettle(const Duration(milliseconds: 16));
      await tester.pump(const Duration(seconds: 2));
      expectClosed(tester);
    });
  });

  group('Order summary', () {
    testWidgets('grows until it scrolls, and shrinks from its end',
        (tester) async {
      await openCase(tester, 'Order summary');
      final small = topOf(tester, surface);
      await tester.tap(find.text('Delivery'));
      await tester.pumpAndSettle();
      expect(topOf(tester, surface), lessThan(small));
      await tester.tap(find.text('Terms of sale'));
      await tester.pumpAndSettle();
      expect(
        topOf(tester, surface),
        moreOrLessEquals(844 * 0.1, epsilon: 1),
      );
      expect(tester.getBottomLeft(surface).dy, 844);

      await tester.fling(find.text('Delivery'), const Offset(0, -300), 6000);
      await tester.pumpAndSettle();
      expect(find.textContaining('12. Prints').hitTestable(), findsOneWidget);

      // Fold it from code, as its title is far up.
      ExpansibleController? controller;
      controller = ExpansibleController.maybeOf(
        tester.element(find.textContaining('12. Prints')),
      );
      controller!.collapse();
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          tester.getBottomLeft(surface).dy,
          moreOrLessEquals(844, epsilon: 0.5),
          reason: 'frame $i',
        );
      }
      await tester.pumpAndSettle();
      expect(find.text('3 prints').hitTestable(), findsOneWidget);
      await slowDrag(
        tester,
        tester.getCenter(find.text('3 prints')),
        const Offset(0, 300),
      );
      expectClosed(tester);
    });

    testWidgets('returns true', (tester) async {
      await openCase(tester, 'Order summary');
      await tester.tap(find.text('Pay \$146'));
      await tester.pumpAndSettle();
      expect(find.text('Paid \$146'), findsOneWidget);
    });
  });

  group('Activity', () {
    testWidgets('every tab moves the sheet from its own top', (tester) async {
      await openCase(tester, 'Activity');
      final top = topOf(tester, surface);
      await tester.drag(find.text('Like 5'), const Offset(0, -500));
      await tester.pumpAndSettle();
      final scrolled = topOf(tester, find.text('Like 12'));

      await tester.fling(find.text('Like 12'), const Offset(-300, 0), 2000);
      await tester.pumpAndSettle();
      expect(topOf(tester, surface), top);
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Reply 2')));
      await gesture.moveBy(const Offset(0, 20));
      await gesture.moveBy(const Offset(0, 80));
      await tester.pump();
      expect(topOf(tester, surface), greaterThan(top + 60));
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(topOf(tester, surface), top);

      await tester.tap(find.text('Likes'));
      await tester.pumpAndSettle();
      expect(topOf(tester, find.text('Like 12')), scrolled);
      await slowDrag(
        tester,
        tester.getCenter(find.text('Like 12')),
        const Offset(0, 200),
      );
      expect(topOf(tester, surface), top, reason: 'the list is scrolled');
    });

    testWidgets('News refreshes and leaves the sheet where it is',
        (tester) async {
      await openCase(tester, 'Activity');
      final top = topOf(tester, surface);
      await tester.tap(find.widgetWithText(Tab, 'News'));
      await tester.pumpAndSettle();
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('News 2')));
      for (var i = 0; i < 15; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 16));
        expect(topOf(tester, surface), top);
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Update 1'), findsWidgets);

      await slowDrag(
        tester,
        tester.getCenter(find.text('Activity')),
        const Offset(0, 400),
      );
      expectClosed(tester);
    });

    testWidgets(
      'works with the scrollbars of a desktop',
      (tester) async {
        await openCase(tester, 'Activity', size: const Size(1200, 800));
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Like 3')),
          kind: PointerDeviceKind.mouse,
        );
        await gesture.moveBy(const Offset(-200, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(-200, 0));
        await tester.pump(const Duration(milliseconds: 100));
        await gesture.up();
        await tester.pumpAndSettle();
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: tester.getCenter(surface),
            scrollDelta: const Offset(0, 200),
          ),
        );
        await tester.pumpAndSettle();
        expect(surface, findsOneWidget);
      },
      variant: TargetPlatformVariant.desktop(),
    );
  });

  group('Place details', () {
    final sheet = find.byType(CustomScrollView);

    testWidgets('its button is at the bottom of the screen at every size',
        (tester) async {
      final button = find.text('Directions');
      await openCase(tester, 'Place details');
      final at = tester.getCenter(button);
      expect(at.dy, inInclusiveRange(844 - 34 - 74, 844 - 34));
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Reviews')),
      );
      for (var i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.getCenter(button).dy, moreOrLessEquals(at.dy));
      }
      await gesture.up();
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.getCenter(button).dy, moreOrLessEquals(at.dy));
      }
      await tester.pumpAndSettle();
      expect(topOf(tester, sheet), moreOrLessEquals(47, epsilon: 1));
    });

    testWidgets('its button leaves with the sheet', (tester) async {
      await openCase(tester, 'Place details');
      final button = find.text('Directions');
      final distance = topOf(tester, button) - topOf(tester, sheet);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Botanical garden')),
      );
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(0, 15));
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          topOf(tester, button) - topOf(tester, sheet),
          moreOrLessEquals(distance),
        );
      }
      expect(topOf(tester, sheet), greaterThan(844 - 420 + 200));
      await gesture.up();
      await tester.pumpAndSettle();
      expectClosed(tester);
    });

    testWidgets('its button is part of the sheet from the first frame',
        (tester) async {
      await pumpHost(
        tester,
        sheetUseCases.singleWhere((it) => it.title == 'Place details').open,
      );
      await tester.tap(find.text('Open it'));
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        expect(
          topOf(tester, find.text('Directions')) - topOf(tester, sheet),
          moreOrLessEquals(420 - 34 - 74 + 27, epsilon: 15),
          reason: 'frame $i',
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
    });

    testWidgets('the carousel scrolls sideways, and opens the sheet upwards',
        (tester) async {
      await openCase(tester, 'Place details');
      final half = topOf(tester, sheet);
      expect(half, moreOrLessEquals(844 - 420, epsilon: 1));
      final carousel = find.byKey(const ValueKey('carousel'));
      await tester.drag(carousel, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(topOf(tester, sheet), half);
      expect(
        tester
            .state<ScrollableState>(
              find.descendant(of: carousel, matching: find.byType(Scrollable)),
            )
            .position
            .pixels,
        greaterThan(200),
      );
      await tester.fling(carousel, const Offset(0, -150), 1500);
      await tester.pumpAndSettle();
      expect(
        topOf(tester, sheet),
        moreOrLessEquals(47, epsilon: 1),
      );
    });

    testWidgets('the header sticks, and moves the sheet at its top',
        (tester) async {
      await openCase(tester, 'Place details');
      await tester.fling(find.text('Reviews'), const Offset(0, -150), 1500);
      await tester.pumpAndSettle();
      final top = topOf(tester, sheet);
      final title = topOf(tester, find.text('Botanical garden'));
      await tester.drag(find.text('Review 4'), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(topOf(tester, find.text('Botanical garden')), title);
      expect(topOf(tester, sheet), top);

      await tester.drag(find.text('Review 8'), const Offset(0, 700));
      await tester.pumpAndSettle();
      expect(topOf(tester, sheet), top);
      await tester.fling(
        find.text('Botanical garden'),
        const Offset(0, 200),
        1500,
      );
      await tester.pumpAndSettle();
      expect(topOf(tester, sheet), moreOrLessEquals(844 - 420, epsilon: 1));
      await tester.fling(
        find.text('Botanical garden'),
        const Offset(0, 200),
        1500,
      );
      await tester.pumpAndSettle();
      expectClosed(tester);
    });
  });

  group('Support chat', () {
    testWidgets('scrolls to the oldest message, and then moves',
        (tester) async {
      await openCase(tester, 'Support chat');
      final top = topOf(tester, surface);
      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, 400));
        await tester.pumpAndSettle();
        expect(topOf(tester, surface), top, reason: 'pull $i');
        if (find.text('Question 1').hitTestable().evaluate().isNotEmpty) break;
      }
      expect(find.text('Question 1').hitTestable(), findsOneWidget);
      await slowDrag(
        tester,
        tester.getCenter(find.text('Question 1')),
        const Offset(0, 400),
      );
      expectClosed(tester);
    });

    testWidgets('shows a sent message above the keyboard', (tester) async {
      await openCase(tester, 'Support chat');
      await tester.drag(find.byType(ListView), const Offset(0, 200));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await setKeyboard(tester, 336);
      final field = tester.getRect(find.byType(TextField));
      expect(field.bottom, lessThanOrEqualTo(844 - 336));
      await tester.enterText(find.byType(TextField), 'Thanks');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      final message = tester.getRect(find.text('Thanks'));
      expect(message.bottom, lessThan(field.top));
      expect(message.bottom, greaterThan(field.top - 60));
      expect(tester.getRect(find.byType(TextField)), field);
    });
  });

  group('Up next', () {
    testWidgets('a held song moves, and the sheet does not', (tester) async {
      await openCase(tester, 'Up next');
      final top = topOf(tester, surface);
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Song 2')));
      await tester.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 15; i++) {
        await gesture.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
        expect(topOf(tester, surface), top);
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        topOf(tester, find.text('Song 2')),
        greaterThan(topOf(tester, find.text('Song 4'))),
      );
      expect(topOf(tester, surface), top);

      // Without holding, the same drag is for the sheet.
      await slowDrag(
        tester,
        tester.getCenter(find.text('Song 3')),
        const Offset(0, 400),
      );
      expectClosed(tester);
    });

    testWidgets('a song that is held at the edge scrolls the list',
        (tester) async {
      await openCase(tester, 'Up next');
      final top = topOf(tester, surface);
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Song 5')));
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveTo(const Offset(195, 840));
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(Offset(0, i.isEven ? -1 : 1));
        expect(topOf(tester, surface), top);
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(topOf(tester, surface), top);
      expect(find.text('Song 20').hitTestable(), findsOneWidget);
    });

    testWidgets('the volume leaves the sheet in place', (tester) async {
      await openCase(tester, 'Up next');
      final top = topOf(tester, surface);
      await tester.drag(find.byType(Slider), const Offset(100, 10));
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(find.byType(Slider)).value, isNot(0.6));
      expect(topOf(tester, surface), top);
    });
  });

  group('Checkout', () {
    testWidgets('goes back step by step, and returns the delivery',
        (tester) async {
      await openCase(tester, 'Checkout');
      await tester.tap(find.text('Choose delivery'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Express'));
      await tester.pumpAndSettle();
      expect(find.text('Review'), findsOneWidget);
      await back(tester);
      expect(find.text('Arrives tomorrow'), findsOneWidget);
      await back(tester);
      expect(find.text('Choose delivery'), findsOneWidget);

      await tester.tap(find.text('Choose delivery'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pickup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Place order'));
      await tester.pumpAndSettle();
      expect(find.text('Ordered with pickup delivery'), findsOneWidget);
      expect(surface, findsNothing);
    });

    testWidgets('a pull on any step moves the whole sheet', (tester) async {
      await openCase(tester, 'Checkout');
      final navigator = find.byWidgetPredicate(
        (widget) => widget is NavigatorPopHandler,
      );
      final top = topOf(tester, navigator);
      Future<void> pull(Finder finder) async {
        final gesture = await tester.startGesture(tester.getCenter(finder));
        await gesture.moveBy(const Offset(0, 20));
        await gesture.moveBy(const Offset(0, 80));
        await tester.pump();
        expect(topOf(tester, navigator), greaterThan(top + 60));
        await tester.pump(const Duration(milliseconds: 200));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(topOf(tester, navigator), top);
      }

      await pull(find.text('Print 3'));
      // The first list stays scrolled below the second one.
      await tester.drag(find.text('Print 5'), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose delivery'));
      await tester.pumpAndSettle();
      await pull(find.text('Express'));
      await back(tester);
      expect(topOf(tester, navigator), top);
      await tester.drag(find.text('Print 8'), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(topOf(tester, navigator), top);
      await pull(find.text('Print 3'));

      await tester.fling(find.text('Print 3'), const Offset(0, 300), 2000);
      await tester.pumpAndSettle();
      expectClosed(tester);
    });

    for (final (name, leave) in [
      (
        'a swipe',
        (WidgetTester tester) =>
            tester.fling(find.text('Express'), const Offset(0, 300), 2000),
      ),
      (
        'a tap outside',
        (WidgetTester tester) => tester.tapAt(const Offset(195, 100)),
      ),
    ]) {
      testWidgets(
        '$name closes the sheet from a later step',
        (tester) async {
          await openCase(tester, 'Checkout');
          await tester.tap(find.text('Choose delivery'));
          await tester.pumpAndSettle();
          await leave(tester);
          await tester.pumpAndSettle();
          expectClosed(tester);
        },
      );
    }
  });

  group('Photo actions', () {
    testWidgets('stays put below a dialog with a keyboard', (tester) async {
      await openCase(tester, 'Photo actions');
      final top = topOf(tester, surface);
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await setKeyboard(tester, 336);
      expect(topOf(tester, surface), top);
      await tester.enterText(find.byType(TextField), 'Summit');
      await tester.tap(find.widgetWithText(TextButton, 'Rename'));
      await setKeyboard(tester, 0);
      expect(find.text('Summit'), findsOneWidget);
      expect(topOf(tester, surface), top);
    });

    testWidgets('a menu closes on its own', (tester) async {
      await openCase(tester, 'Photo actions');
      await tester.tap(find.text('Original'));
      await tester.pumpAndSettle();
      await back(tester);
      expect(surface, findsOneWidget);
      await tester.tap(find.text('Original'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Small'));
      await tester.pumpAndSettle();
      expect(find.text('Small'), findsOneWidget);
    });

    testWidgets('only the sheet on top is swiped away', (tester) async {
      await openCase(tester, 'Photo actions');
      final top = topOf(tester, surface);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.fling(
        find.text('Delete this photo?'),
        const Offset(0, 150),
        1500,
      );
      await tester.pumpAndSettle();
      expect(find.text('Delete this photo?'), findsNothing);
      expect(topOf(tester, surface), top);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete for good'));
      await tester.pumpAndSettle();
      expectClosed(tester);
      expect(find.text('Alpine lake deleted'), findsOneWidget);
    });

    testWidgets('makes way for the next sheet', (tester) async {
      await openCase(tester, 'Photo actions');
      await tester.tap(find.text('Move to album'));
      await tester.pumpAndSettle();
      expect(surface, findsOneWidget);
      await tester.tap(find.text('Prints'));
      await tester.pumpAndSettle();
      expectClosed(tester);
      expect(find.text('Moved to Prints'), findsOneWidget);
    });
  });

  group('Library', () {
    bool isOpen(WidgetTester tester) => tester
        .widgetList<ListTile>(
          find.byType(ListTile, skipOffstage: false),
        )
        .any((tile) => tile.selected);

    final ways = <String, Future<void> Function(WidgetTester)>{
      'a swipe': (tester) => tester.fling(
            find.byType(SheetHandle).last,
            const Offset(0, 200),
            1500,
          ),
      'a tap outside': (tester) => tester.tapAt(const Offset(350, 700 - 580)),
      'back': (tester) => tester.binding.handlePopRoute(),
    };
    for (final MapEntry(key: name, value: leave) in ways.entries) {
      testWidgets('the state follows $name, one sheet at a time',
          (tester) async {
        await openCase(tester, 'Library');
        await tester.tap(find.text('Night garden'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Notes'));
        await tester.pumpAndSettle();
        expect(surface, findsNWidgets(2));

        await leave(tester);
        await tester.pumpAndSettle();
        expect(surface, findsOneWidget);
        expect(isOpen(tester), isTrue);
        await leave(tester);
        await tester.pumpAndSettle();
        expect(surface, findsNothing);
        expect(isOpen(tester), isFalse);

        // It can be opened again.
        await tester.tap(find.text('Night garden'));
        await tester.pumpAndSettle();
        expect(surface, findsOneWidget);
      });
    }
  });

  group('Mini player', () {
    final player = find.byWidgetPredicate(
      (widget) => widget is Material && widget.color == const Color(0xff10251a),
    );

    testWidgets('leaves the page usable, down to its last song',
        (tester) async {
      await openCase(tester, 'Mini player');
      expect(topOf(tester, player), 844 - 72 - 34);
      await tester.fling(find.text('Song 5'), const Offset(0, -500), 9000);
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.widgetWithText(ListTile, 'Song 30')).dy,
        lessThanOrEqualTo(topOf(tester, player)),
      );
      await tester.tap(find.text('Song 30'));
      await tester.pumpAndSettle();
      expect(find.text('Playing song 30'), findsOneWidget);
    });

    testWidgets('covers the page, and back collapses it first', (tester) async {
      await openCase(tester, 'Mini player');
      await tester.tap(find.text('Playing song 1'));
      await tester.pumpAndSettle();
      expect(topOf(tester, player), 0);
      expect(
        topOf(tester, find.byTooltip('Collapse')),
        greaterThanOrEqualTo(47),
      );
      expect(find.text('Playing song 1'), findsNothing);
      await back(tester);
      expect(topOf(tester, player), 844 - 72 - 34);
      await back(tester);
      expectClosed(tester);
    });

    testWidgets('a pull up opens it, and scrolled lyrics keep it open',
        (tester) async {
      await openCase(tester, 'Mini player');
      await tester.fling(
        find.text('Playing song 1'),
        const Offset(0, -200),
        1500,
      );
      await tester.pumpAndSettle();
      expect(topOf(tester, player), 0);
      await tester.drag(
        find.text('Line 3 of the lyrics'),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, 250));
      await tester.pumpAndSettle();
      expect(topOf(tester, player), 0);
      await tester.drag(find.byType(ListView).last, const Offset(0, 250));
      await tester.pumpAndSettle();
      await tester.fling(
        find.byType(ListView).last,
        const Offset(0, 300),
        2000,
      );
      await tester.pumpAndSettle();
      expect(topOf(tester, player), 844 - 72 - 34);
      // It can't be thrown away.
      await tester.fling(
        find.text('Playing song 1'),
        const Offset(0, 60),
        3000,
      );
      await tester.pumpAndSettle();
      expect(topOf(tester, player), 844 - 72 - 34);
    });

    testWidgets('stays a page when the phone turns', (tester) async {
      await openCase(tester, 'Mini player');
      await tester.tap(find.text('Playing song 1'));
      await tester.pumpAndSettle();
      tester.view
        ..physicalSize = const Size(844, 390)
        ..padding = const FakeViewPadding(left: 47, right: 47, bottom: 21);
      await tester.pumpAndSettle();
      expect(tester.getRect(player), const Rect.fromLTWH(0, 0, 844, 390));
      await tester.tap(find.byTooltip('Collapse'));
      await tester.pumpAndSettle();
      expect(topOf(tester, player), 390 - 72 - 21);
    });
  });

  group('Upload', () {
    Future<void> openRunning(WidgetTester tester) async {
      await pumpHost(
        tester,
        sheetUseCases.singleWhere((it) => it.title == 'Upload').open,
      );
      await tester.tap(find.text('Open it'));
      await tester.pump();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    final ways = <String, Future<void> Function(WidgetTester)>{
      'a swipe': (tester) =>
          tester.fling(find.byType(SheetHandle), const Offset(0, 200), 1500),
      'a tap outside': (tester) => tester.tapAt(const Offset(195, 100)),
      'back': (tester) => tester.binding.handlePopRoute(),
    };
    for (final MapEntry(key: name, value: leave) in ways.entries) {
      testWidgets('$name only closes it once it is done', (tester) async {
        await openRunning(tester);
        final bottom = tester.getBottomLeft(surface).dy;
        expect(bottom, 844);
        await leave(tester);
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(tester.getBottomLeft(surface).dy, 844);
        expect(
          find.text('The sheet closes when the upload is done'),
          findsOneWidget,
        );
        await tester.pumpAndSettle();
        expect(find.text('All done'), findsOneWidget);
        await leave(tester);
        await tester.pumpAndSettle();
        expectClosed(tester);
      });
    }
  });

  group('content', () {
    const content = Key('content');

    testWidgets(
      'a sheet beside the cutouts has no padding for them',
      (tester) async {
        late EdgeInsets padding;
        await pumpHost(
          tester,
          size: const Size(844, 390),
          (context) => context.showDismissibleSheet<void>(
            builder: (context, _) {
              padding = MediaQuery.paddingOf(context);
              return const Material(
                child: SizedBox(key: content, width: 640, height: 200),
              );
            },
          ),
        );
        await tester.tap(find.text('Open it'));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.byKey(content)).dx, 102);
        expect(padding, const EdgeInsets.only(bottom: 21));
      },
    );

    testWidgets(
      'content can be centered in what is visible at a small detent',
      (tester) async {
        await pumpHost(
          tester,
          (context) => context.showDismissibleSheet<void>(
            detents: const [
              DismissibleSheetDetent.fraction(0.3),
              DismissibleSheetDetent.fraction(0.9),
            ],
            builder: (_, __) => const Material(
              child: DismissibleSheetVisibleArea(
                child: Center(
                  child: SizedBox.square(key: content, dimension: 8),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open it'));
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(find.byKey(content)).dy,
          moreOrLessEquals(844 * 0.85),
        );
      },
    );
  });
}
