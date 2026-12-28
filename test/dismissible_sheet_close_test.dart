import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');

/// A page above another one, which a pop too many would close.
Future<BuildContext> _pumpPage(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: Text('Home'))),
  );
  Navigator.of(tester.element(find.text('Home'))).push(
    MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Page'))),
  );
  await tester.pumpAndSettle();
  return tester.element(find.text('Page'));
}

Widget _content([Widget? child]) =>
    Material(key: _sheet, child: SizedBox(height: 200, child: child));

void main() {
  late BuildContext inside;
  Widget remember() => Builder(
        builder: (context) {
          inside = context;
          return const Text('Inside');
        },
      );

  testWidgets('closes the sheet once, with its result', (tester) async {
    final page = await _pumpPage(tester);
    final result = page.showDismissibleSheet<int>(
      builder: (_, __) => _content(remember()),
    );
    await tester.pumpAndSettle();

    expect(inside.closeDismissibleSheet(1), isTrue);
    // A second tap before the next frame, and one while the sheet leaves.
    expect(inside.closeDismissibleSheet(2), isFalse);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(_sheet), findsOneWidget);
    expect(inside.closeDismissibleSheet(3), isFalse);
    await tester.pumpAndSettle();

    expect(await result, 1);
    expect(find.byKey(_sheet), findsNothing);
    expect(find.text('Page'), findsOneWidget);
    // Such as after an `await` that took longer than the sheet was open.
    expect(inside.closeDismissibleSheet(4), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Page'), findsOneWidget);
  });

  testWidgets('does nothing below another route', (tester) async {
    final page = await _pumpPage(tester);
    page.showDismissibleSheet<void>(
      builder: (_, __) => _content(remember()),
    );
    await tester.pumpAndSettle();
    showDialog<void>(context: inside, builder: (_) => const Text('Dialog'));
    await tester.pumpAndSettle();

    expect(inside.closeDismissibleSheet(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Dialog'), findsOneWidget);
    expect(find.byKey(_sheet), findsOneWidget);
  });

  testWidgets('closes the whole sheet from a step in it', (tester) async {
    final page = await _pumpPage(tester);
    final steps = GlobalKey<NavigatorState>();
    final result = page.showDismissibleSheet<String>(
      builder: (_, __) => _content(
        Navigator(
          key: steps,
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: (_) => const Text('First')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    steps.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => remember()));
    await tester.pumpAndSettle();

    expect(inside.closeDismissibleSheet('done'), isTrue);
    await tester.pumpAndSettle();
    expect(await result, 'done');
    expect(find.byKey(_sheet), findsNothing);
    expect(find.text('Page'), findsOneWidget);
  });

  testWidgets('leaves a page without a modal sheet alone', (tester) async {
    await _pumpPage(tester);
    Navigator.of(tester.element(find.text('Page'))).push(
      MaterialPageRoute<void>(
        builder: (_) => DismissibleSheet(builder: (_, __) => remember()),
      ),
    );
    await tester.pumpAndSettle();
    expect(inside.closeDismissibleSheet(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Inside'), findsOneWidget);
  });

  testWidgets('closes a sheet with local history entries', (tester) async {
    final page = await _pumpPage(tester);
    final result = page.showDismissibleSheet<int>(
      builder: (_, __) => _content(remember()),
    );
    await tester.pumpAndSettle();
    var removed = 0;
    for (var i = 0; i < 2; i++) {
      ModalRoute.of(inside)!.addLocalHistoryEntry(
        LocalHistoryEntry(onRemove: () => removed++),
      );
    }

    expect(inside.closeDismissibleSheet(1), isTrue);
    await tester.pumpAndSettle();
    expect(removed, 2);
    expect(await result, 1);
    expect(find.byKey(_sheet), findsNothing);
    expect(find.text('Page'), findsOneWidget);
  });

  group('maybeCloseDismissibleSheet', () {
    testWidgets('closes the sheet once, with its result', (tester) async {
      final page = await _pumpPage(tester);
      final result = page.showDismissibleSheet<int>(
        builder: (_, __) => _content(remember()),
      );
      await tester.pumpAndSettle();
      expect(inside.maybeCloseDismissibleSheet(1), isTrue);
      expect(inside.maybeCloseDismissibleSheet(2), isFalse);
      await tester.pump(const Duration(milliseconds: 50));
      expect(inside.maybeCloseDismissibleSheet(3), isFalse);
      await tester.pumpAndSettle();
      expect(await result, 1);
      expect(find.byKey(_sheet), findsNothing);
      expect(find.text('Page'), findsOneWidget);
    });

    testWidgets('asks a PopScope, and tells it the result', (tester) async {
      final page = await _pumpPage(tester);
      final asked = <(bool, Object?)>[];
      page.showDismissibleSheet<int>(
        builder: (_, __) => PopScope<Object?>(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) =>
              asked.add((didPop, result)),
          child: _content(remember()),
        ),
      );
      await tester.pumpAndSettle();
      expect(inside.maybeCloseDismissibleSheet(1), isFalse);
      await tester.pumpAndSettle();
      expect(asked, [(false, 1)]);
      expect(find.byKey(_sheet), findsOneWidget);
      // The one that doesn't ask.
      expect(inside.closeDismissibleSheet(2), isTrue);
      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
    });

    testWidgets('only removes a local history entry', (tester) async {
      final page = await _pumpPage(tester);
      page.showDismissibleSheet<int>(
        builder: (_, __) => _content(remember()),
      );
      await tester.pumpAndSettle();
      var removed = 0;
      ModalRoute.of(inside)!.addLocalHistoryEntry(
        LocalHistoryEntry(onRemove: () => removed++),
      );
      expect(inside.maybeCloseDismissibleSheet(1), isFalse);
      await tester.pumpAndSettle();
      expect(removed, 1);
      expect(find.byKey(_sheet), findsOneWidget);
    });
  });
}
