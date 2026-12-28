import 'dart:math' show max;

import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _frame = Duration(milliseconds: 16);
const _heights = [20.0, 150.0, 300.0];

void _keyboard(WidgetTester tester, double height) =>
    tester.view.viewInsets = FakeViewPadding(bottom: height);

void _usePhone(WidgetTester tester) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
}

Rect _rect(WidgetTester tester) => tester.getRect(find.byKey(_sheet));

Widget _content({ValueChanged<double>? onInset, FocusNode? focus}) => Builder(
      builder: (context) {
        onInset?.call(DismissibleSheet.keyboardInsetOf(context));
        return Material(
          key: _sheet,
          child: SizedBox(
            height: 100,
            child: focus == null ? null : TextField(focusNode: focus),
          ),
        );
      },
    );

void main() {
  group('the keyboard of a dialog above a nested navigator', () {
    for (final isModal in [true, false]) {
      testWidgets('does not move a sheet in it, modal: $isModal',
          (tester) async {
        _usePhone(tester);
        await tester.pumpWidget(
          MaterialApp(
            home: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => Material(
                  child: Stack(
                    children: [
                      const Text('Tab'),
                      if (!isModal)
                        DismissibleSheet(builder: (_, __) => _content()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final tab = tester.element(find.text('Tab'));
        if (isModal) {
          tab.showDismissibleSheet<void>(builder: (_, __) => _content());
        }
        await tester.pumpAndSettle();
        final rest = _rect(tester);
        expect(rest.bottom, 800);

        showDialog<void>(
          context: tab,
          builder: (_) => const Dialog(child: TextField(autofocus: true)),
        );
        await tester.pumpAndSettle();
        for (final height in _heights) {
          _keyboard(tester, height);
          await tester.pump(_frame);
          expect(_rect(tester), rest);
        }

        // The dialog goes before its keyboard does.
        Navigator.of(tab, rootNavigator: true).pop();
        for (final height in _heights.reversed) {
          _keyboard(tester, height);
          await tester.pump(_frame);
          expect(_rect(tester), rest);
        }
      });
    }
  });

  testWidgets('the keyboard of an opaque page does not lift a sheet below it',
      (tester) async {
    _usePhone(tester);
    await tester.pumpWidget(const MaterialApp(home: Text('Home')));
    final home = tester.element(find.text('Home'));
    home.showDismissibleSheet<void>(builder: (_, __) => _content());
    await tester.pumpAndSettle();
    final rest = _rect(tester);

    final navigator = Navigator.of(home);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: TextField()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(TextField));
    for (final height in _heights) {
      _keyboard(tester, height);
      await tester.pump(_frame);
    }
    await tester.pumpAndSettle();

    navigator.pop();
    for (final height in [300.0, ..._heights.reversed, 0.0]) {
      _keyboard(tester, height);
      await tester.pump(_frame);
      expect(_rect(tester).bottom, rest.bottom);
    }
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
  });

  group('a drag that closes the keyboard', () {
    for (final (name, detents) in [
      ('without detents', null),
      ('with detents', const [DismissibleSheetDetent.pixels(250)]),
    ]) {
      for (final distance in [60.0, 200.0]) {
        testWidgets('only moves the sheet by $distance, $name', (tester) async {
          _usePhone(tester);
          await tester.pumpWidget(const MaterialApp(home: Text('Home')));
          final focus = FocusNode();
          addTearDown(focus.dispose);
          tester.element(find.text('Home')).showDismissibleSheet<void>(
                dismissKeyboardOnDrag: true,
                detents: detents,
                builder: (_, __) => Material(
                  key: _sheet,
                  child: SizedBox(
                    height: 250,
                    child: Column(
                      children: [
                        const SizedBox(height: 100),
                        TextField(focusNode: focus),
                      ],
                    ),
                  ),
                ),
              );
          await tester.pumpAndSettle();
          focus.requestFocus();
          _keyboard(tester, 300);
          await tester.pumpAndSettle();
          expect(_rect(tester).top, 250);

          final gesture = await tester.startGesture(const Offset(200, 270));
          await gesture.moveBy(const Offset(0, 20));
          await tester.pump(_frame);
          final start = _rect(tester).top;
          expect(focus.hasFocus, isFalse);
          for (var i = 1; i <= 20; i++) {
            await gesture.moveBy(Offset(0, distance / 20));
            _keyboard(tester, max(0, 300 - i * 25));
            await tester.pump(_frame);
            expect(
              _rect(tester).top,
              moreOrLessEquals(start + distance * i / 20),
            );
          }
          await tester.pump(const Duration(milliseconds: 300));
          await gesture.moveBy(Offset.zero);

          // From there it goes down, without a jump, to rest or to leave.
          await gesture.up();
          var last = _rect(tester).top;
          while (tester.hasRunningAnimations) {
            await tester.pump(const Duration(milliseconds: 8));
            if (find.byKey(_sheet).evaluate().isEmpty) break;
            final top = _rect(tester).top;
            expect(top - last, inInclusiveRange(-1, 60));
            last = top;
          }
          if (distance == 60) {
            expect(_rect(tester), const Rect.fromLTRB(0, 550, 400, 800));
          } else {
            expect(find.byKey(_sheet), findsNothing);
            expect(last, greaterThan(760));
          }
        });
      }
    }
  });

  for (final bar in [0.0, 80.0]) {
    testWidgets('a drag that closes the keyboard sticks above a bar of $bar',
        (tester) async {
      _usePhone(tester);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final insets = <double>{};
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: SizedBox(height: bar),
            body: Stack(
              children: [
                DismissibleSheet(
                  onDismissed: () {},
                  dismissKeyboardOnDrag: true,
                  builder: (context, _) {
                    insets.add(DismissibleSheet.keyboardInsetOf(context));
                    return Material(
                      key: _sheet,
                      child: SizedBox(
                        height: 150,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: TextField(focusNode: focus),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final rest = _rect(tester);
      focus.requestFocus();
      _keyboard(tester, 300);
      await tester.pumpAndSettle();
      expect(_rect(tester).bottom, 500);

      final gesture = await tester.startGesture(const Offset(200, 480));
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump(_frame);
      final start = _rect(tester).top;
      insets.clear();
      for (var i = 1; i <= 15; i++) {
        await gesture.moveBy(const Offset(0, 1));
        _keyboard(tester, 300 - i * 20);
        await tester.pump(_frame);
        expect(_rect(tester).top, moreOrLessEquals(start + i));
      }
      expect(insets.difference({300}), isEmpty);
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_rect(tester), rest);
    });
  }

  testWidgets('a second drag while the room of the keyboard closes sticks too',
      (tester) async {
    _usePhone(tester);
    await tester.pumpWidget(const MaterialApp(home: Text('Home')));
    final focus = FocusNode();
    addTearDown(focus.dispose);
    tester.element(find.text('Home')).showDismissibleSheet<void>(
          dismissKeyboardOnDrag: true,
          builder: (_, __) => Material(
            key: _sheet,
            child: SizedBox(
              height: 250,
              child: Align(
                alignment: Alignment.topCenter,
                child: TextField(focusNode: focus),
              ),
            ),
          ),
        );
    await tester.pumpAndSettle();
    focus.requestFocus();
    _keyboard(tester, 300);
    await tester.pumpAndSettle();

    final first = await tester.startGesture(const Offset(200, 400));
    await first.moveBy(const Offset(0, 30));
    await first.moveBy(const Offset(0, 10));
    _keyboard(tester, 0);
    await tester.pump(const Duration(milliseconds: 200));
    await first.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final released = _rect(tester).top;
    expect(released, inExclusiveRange(300, 540));

    final second = await tester.startGesture(Offset(200, released + 100));
    await second.moveBy(const Offset(0, 30));
    await tester.pump(_frame);
    final start = _rect(tester).top;
    for (var i = 1; i <= 5; i++) {
      await second.moveBy(const Offset(0, 4));
      await tester.pump(_frame);
      expect(_rect(tester).top, moreOrLessEquals(start + i * 4));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await second.up();
    await tester.pumpAndSettle();
    expect(_rect(tester), const Rect.fromLTRB(0, 550, 400, 800));
  });

  group('keyboardInsetOf in a Scaffold that makes room', () {
    late double inset;

    Future<(FocusNode, BuildContext)> open(
      WidgetTester tester, {
      Widget? bottom,
    }) async {
      _usePhone(tester);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: bottom,
            body: Stack(
              children: [
                const Text('Map'),
                DismissibleSheet(
                  builder: (_, __) => _content(
                    focus: focus,
                    onInset: (value) => inset = value,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(inset, 0);
      return (focus, tester.element(find.text('Map')));
    }

    // Above a bar, the body keeps its size for the last part of the keyboard.
    for (final bar in [0.0, 80.0]) {
      testWidgets('follows the keyboard above a bar of $bar', (tester) async {
        final (focus, _) = await open(tester, bottom: SizedBox(height: bar));
        focus.requestFocus();
        for (final height in [..._heights, ..._heights.reversed, 0.0]) {
          _keyboard(tester, height);
          await tester.pump(_frame);
          expect(inset, height);
        }
      });
    }

    testWidgets('is in logical pixels', (tester) async {
      final (focus, _) = await open(tester);
      tester.view
        ..devicePixelRatio = 2
        ..physicalSize = const Size(800, 1600);
      focus.requestFocus();
      _keyboard(tester, 600);
      await tester.pumpAndSettle();
      expect(inset, 300);
    });

    testWidgets('is 0 for the keyboard of a dialog', (tester) async {
      final (_, map) = await open(tester);
      showDialog<void>(
        context: map,
        builder: (_) => const Dialog(child: TextField(autofocus: true)),
      );
      await tester.pumpAndSettle();
      for (final height in _heights) {
        _keyboard(tester, height);
        await tester.pump(_frame);
        expect(inset, 0);
      }
    });
  });
}
