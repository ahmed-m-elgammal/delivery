// What the item page says before an amount is picked.
//
// The page printed "from 45 EGP" for rice, which is the kilo price read as if
// it were the price of the item - and beside three amounts it reads as a
// discount that is not there. A weighed item's figure is the kilo price, so
// the page says so until the customer picks an amount and the server prices it.
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/item_fixtures.dart';

const _rice = Product(
  id: 'rice-v',
  nameEn: 'Rice',
  nameAr: 'رز',
  sectionId: 'grains',
  pricePiasters: 4500,
  descriptionEn: '',
  descriptionAr: '',
  soldByWeight: true,
  pricePerKgPiasters: 4500,
  weightOptions: [
    WeightOption(id: 'w-500', grams: 500),
    WeightOption(id: 'w-1000', grams: 1000),
  ],
);

Widget _host() => MaterialApp(
  theme: brandTestTheme(),
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(
    body: SingleChildScrollView(
      child: ItemExpandedBlock(
        vendor: testVendor,
        product: _rice,
        cartRepository: InMemoryCartRepository(),
        pricing: FakeItemPricing(),
      ),
    ),
  ),
);

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('a weighed item says per kg, not "from"', (tester) async {
    tester.view.physicalSize = const Size(1170, 4800);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host());
    await settleItem(tester);

    expect(find.text('per kg'), findsOneWidget);
    expect(find.textContaining('from'), findsNothing,
        reason: 'the kilo price is not a starting price');
    expect(find.textContaining('45'), findsWidgets);
  });
}
