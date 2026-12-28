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
