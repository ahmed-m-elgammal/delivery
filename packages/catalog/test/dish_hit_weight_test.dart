import 'package:catalog/catalog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// A weighed dish on a search card (reviewer fault A1).
///
/// The card used to print whatever the search function called a price, and for
/// a weighed item that was the anchor variant's zero. Now the function sends the
/// kilo price and says it is one, and the card prints the unit beside it: a
/// number without "per kg" is the price of a bag of rice that does not exist.
class _Hits implements DishSearchRepository {
  @override
  Future<List<DishHit>> search(String query, {bool openOnly = false}) async => [
    const DishHit(
      itemId: 'rice',
      variantId: 'rice-v',
      vendorId: 'market',
      nameEn: 'Rice',
      nameAr: 'رز',
      vendorNameEn: 'Market',
      vendorNameAr: 'سوق',
      pricePiasters: 4500,
      isOpen: true,
      soldByWeight: true,
    ),
    const DishHit(
      itemId: 'tea',
      variantId: 'tea-v',
      vendorId: 'market',
      nameEn: 'Tea',
      nameAr: 'شاي',
      vendorNameEn: 'Market',
      vendorNameAr: 'سوق',
      pricePiasters: 10000,
      isOpen: true,
    ),
  ];
}

Future<void> _search(WidgetTester tester, Locale locale) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: SearchScreen(repository: _Hits(), onOpenVendor: (_) {}),
    ),
  );
  await tester.enterText(find.byType(TextField), 'ri');
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a weighed dish says its price is per kilo', (tester) async {
    await _search(tester, const Locale('en'));
    expect(find.text('Rice'), findsOneWidget);
    expect(find.text('per kg'), findsOneWidget,
        reason: 'the kilo price is not the price of a bag');
    // the plain dish beside it says nothing about weight
    expect(find.text('Tea'), findsOneWidget);
  });

  testWidgets('the Arabic card says it too', (tester) async {
    await _search(tester, const Locale('ar'));
    expect(find.text('للكيلو'), findsOneWidget);
  });
}
