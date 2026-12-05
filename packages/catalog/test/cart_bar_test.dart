import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/cart_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(int itemCount, {int total = 9500}) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(
    bottomNavigationBar: CartBar(
      itemCount: itemCount,
      totalPiasters: total,
      onTap: () {},
    ),
  ),
);

void main() {
  testWidgets('an empty cart shows no bar at all', (tester) async {
    await tester.pumpWidget(_host(0));
    await tester.pumpAndSettle();
    expect(find.text('View cart'), findsNothing);
  });

  testWidgets('the first item brings the bar in', (tester) async {
    await tester.pumpWidget(_host(0));
    await tester.pumpAndSettle();
    expect(find.text('View cart'), findsNothing);

    await tester.pumpWidget(_host(1));
    await tester.pump();
    // mid-entrance the bar is on screen but not yet at full height
    expect(find.text('View cart'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('View cart'), findsOneWidget);
    expect(find.textContaining('1 item ·'), findsOneWidget);
  });

  testWidgets('the bar stays put while the count goes up', (tester) async {
    await tester.pumpWidget(_host(1));
    await tester.pumpAndSettle();
    final settled = tester.getSize(find.text('View cart'));

    await tester.pumpWidget(_host(2));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.text('View cart')), settled);
  });
}
