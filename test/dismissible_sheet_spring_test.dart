import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheet = Key('sheet');
const _low = DismissibleSheetDetent.pixels(200);
const _high = DismissibleSheetDetent.pixels(500);
const _max = DismissibleSheetDetent.pixels(560);
const _page = DismissibleSheetDetent.fullPage();

void main() {
  /// Moves a sheet from [_low] to [target], and returns the highest that its top
  /// got, and where it came to rest.
  Future<({double highest, double rest})> open(
    WidgetTester tester, {
    required DismissibleSheetDetent target,
    DismissibleSheetDetent largest = _high,
  }) async {
    final sheet = DismissibleSheetController();
    addTearDown(sheet.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            DismissibleSheet(
              sheetController: sheet,
              detents: [_low, target, if (largest != target) largest],
              builder: (_, __) => const Material(
                key: _sheet,
                child: SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    sheet.animateTo(target);
    var highest = double.infinity;
    for (var i = 0; i < 1500; i++) {
      await tester.pump(const Duration(milliseconds: 1));
      final rect = tester.getRect(find.byKey(_sheet));
      expect(rect.bottom, greaterThanOrEqualTo(600), reason: 'a gap below');
      if (rect.top < highest) highest = rect.top;
    }
    expect(tester.hasRunningAnimations, isFalse);
    return (highest: highest, rest: tester.getTopLeft(find.byKey(_sheet)).dy);
  }

  testWidgets('settles slightly past a snap point', (tester) async {
    final result = await open(tester, target: _high, largest: _max);
    expect(result.rest, 100);
    expect(result.highest, inInclusiveRange(95, 99.5));
  });

  testWidgets('does not overshoot as a full page', (tester) async {
    final result = await open(tester, target: _page, largest: _page);
    expect(result.rest, 0);
    expect(result.highest, greaterThan(-0.01));
  });

  testWidgets('does not overshoot at its largest size', (tester) async {
    final result = await open(tester, target: _high);
    expect(result.rest, 100);
    expect(result.highest, greaterThan(99.99));
  });

  testWidgets('a sheet of the size of its content shows no gap',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    tester.element(find.byType(Scaffold)).showDismissibleSheet<void>(
          builder: (_, __) => const Material(
            key: _sheet,
            child: SizedBox(height: 300, width: double.infinity),
          ),
        );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(400, 400));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 10));
    }
    await gesture.up();
    for (var i = 0; i < 1000; i++) {
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.getRect(find.byKey(_sheet)).top, greaterThan(299.99));
    }
    expect(tester.getRect(find.byKey(_sheet)).top, 300);
  });
}
