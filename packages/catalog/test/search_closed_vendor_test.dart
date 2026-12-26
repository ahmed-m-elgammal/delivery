import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The state is the vendor's: one Open or Closed per vendor, and a dish at a
/// closed vendor is shown but cannot be opened.
class _Hits implements DishSearchRepository {
  @override
  Future<List<DishHit>> search(String query, {bool openOnly = false}) async => [
    const DishHit(
      itemId: 'shawarma',
      variantId: 'shawarma',
      vendorId: 'abu-tarek',
      nameEn: 'Chicken shawarma',
      nameAr: 'شاورما فراخ',
      vendorNameEn: 'Abu Tarek Restaurant',
      vendorNameAr: 'مطعم أبو طارق',
      pricePiasters: 7000,
      isOpen: true,
    ),
    const DishHit(
      itemId: 'grilled',
      variantId: 'grilled',
      vendorId: 'abu-tarek',
      nameEn: 'Grilled chicken',
      nameAr: 'فراخ مشوية',
      vendorNameEn: 'Abu Tarek Restaurant',
      vendorNameAr: 'مطعم أبو طارق',
      pricePiasters: 11000,
      isOpen: true,
    ),
    const DishHit(
      itemId: 'bread',
      variantId: 'bread',
      vendorId: 'nour-bakery',
      nameEn: 'Baladi bread',
      nameAr: 'عيش بلدي',
      vendorNameEn: 'Nour Bakery',
      vendorNameAr: 'مخبز النور',
      pricePiasters: 500,
      isOpen: false,
    ),
    const DishHit(
      itemId: 'cake',
      variantId: 'cake',
      vendorId: 'nour-bakery',
      nameEn: 'Date cake',
      nameAr: 'كيكة بلح',
      vendorNameEn: 'Nour Bakery',
      vendorNameAr: 'مخبز النور',
      pricePiasters: 3000,
      isOpen: false,
    ),
  ];
}

Future<void> _search(
  WidgetTester tester,
  Locale locale,
  void Function(String vendorId) onOpenVendor,
) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: SearchScreen(repository: _Hits(), onOpenVendor: onOpenVendor),
    ),
  );
  await tester.enterText(find.byType(TextField), 'ab');
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Open and Closed are said once per vendor, not once per dish', (
    tester,
  ) async {
    await _search(tester, const Locale('en'), (_) {});
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Closed'), findsOneWidget);
    expect(find.text('Abu Tarek Restaurant'), findsOneWidget);
    expect(find.text('Nour Bakery'), findsOneWidget);
  });

  testWidgets('a closed vendor\'s dish cannot be opened', (tester) async {
    final opened = <String>[];
    await _search(tester, const Locale('en'), opened.add);
    await tester.tap(find.text('Baladi bread'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
  });

  testWidgets('an open vendor\'s dish opens that vendor', (tester) async {
    final opened = <String>[];
    await _search(tester, const Locale('en'), opened.add);
    await tester.tap(find.text('Grilled chicken'));
    await tester.pumpAndSettle();
    expect(opened, ['abu-tarek']);
  });

  testWidgets('the Arabic list says the state once as well', (tester) async {
    await _search(tester, const Locale('ar'), (_) {});
    expect(find.text('مفتوح'), findsOneWidget);
    expect(find.text('مغلق'), findsOneWidget);
  });
}
