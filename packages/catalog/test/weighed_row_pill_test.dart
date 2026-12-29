// The pill on a menu row says which thing the customer still has to pick.
//
// A weighed item has no options: the choice is the amount. The row said
// "Choose options" for it, which sends the customer looking for a list that is
// not there.
import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/menu_item_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

const _shawarma = Product(
  id: 'shawarma',
  nameEn: 'Shawarma',
  nameAr: 'شاورما',
  sectionId: 'grills',
  pricePiasters: 7000,
  descriptionEn: '',
  descriptionAr: '',
);

Widget _host(Product product, {bool hasOptions = false}) => MaterialApp(
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(
    body: MenuItemRow(
      product: product,
      onAdd: () {},
      hasOptions: hasOptions,
    ),
  ),
);

void main() {
  testWidgets('a weighed row asks for an amount, not for options', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_rice));
    await tester.pumpAndSettle();
    expect(find.text('Choose amount'), findsOneWidget);
    expect(find.text('Choose options'), findsNothing);
  });

  testWidgets('a row with real options still asks for options', (tester) async {
    await tester.pumpWidget(_host(_shawarma, hasOptions: true));
    await tester.pumpAndSettle();
    expect(find.text('Choose options'), findsOneWidget);
  });

  testWidgets('the weighed row says per kg beside its figure', (tester) async {
    await tester.pumpWidget(_host(_rice));
    await tester.pumpAndSettle();
    expect(find.text('per kg'), findsOneWidget);
  });
}
