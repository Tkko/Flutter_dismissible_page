import 'package:dismissible_page_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the page and the sheet of the small example are dragged away',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SimpleExample()));
    // It has no size to tap before it is decoded.
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(SimpleExample.imagePath),
        tester.element(find.byType(SimpleExample)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Hero));
    await tester.pumpAndSettle();
    expect(find.byType(DetailsPage), findsOneWidget);
    await tester.fling(
      find.byType(DetailsPage),
      const Offset(0, 400),
      1500,
    );
    await tester.pumpAndSettle();
    expect(find.byType(DetailsPage), findsNothing);

    await tester.tap(find.text('Open a sheet'));
    await tester.pumpAndSettle();
    await tester.fling(find.text('Item 2'), const Offset(0, 250), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Item 2'), findsNothing);

    await tester.tap(find.text('Open a sheet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Item 2'));
    await tester.pumpAndSettle();
    expect(find.text('You picked item 2'), findsOneWidget);
  });
}
