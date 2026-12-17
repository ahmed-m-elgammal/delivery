import 'package:catalog/catalog.dart';
import 'package:catalog/l10n/catalog_localizations_ar.dart';
import 'package:catalog/l10n/catalog_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

Vendor _vendor({
  String name = 'Abu Tarek Restaurant',
  int fee = 1500,
  double? distance = 4100,
  bool open = true,
}) => Vendor(
  id: 'v1',
  nameEn: name,
  nameAr: name,
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 45,
  etaMaxMinutes: 45,
  deliveryFeePiasters: fee,
  status: open ? VendorStatus.open : VendorStatus.closed,
  hoursLineEn: '',
  hoursLineAr: '',
  categoriesEn: const [],
  categoriesAr: const [],
  fleet: DeliveryFleet.marketak,
  promoEn: '20% off',
  promoAr: 'خصم 20%',
  distanceMeters: distance,
);

Future<void> _pump(
  WidgetTester tester,
  Vendor vendor, {
  Locale locale = const Locale('en'),
  void Function(String id)? onOpen,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: brandTestTheme(),
      localizationsDelegates: const [
        ...CatalogLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CatalogLocalizations.supportedLocales,
      home: Scaffold(
        body: VendorMapCard(
          vendor: vendor,
          onClose: () {},
          // a card only draws its button when something can open it; the tests
          // that care pass their own handler
          onOpen: onOpen ?? (_) {},
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('the fee carries its currency, the button names no shop', (
    tester,
  ) async {
    await _pump(tester, _vendor());
    // 1500 piasters is 15 EGP, and the unit is on the card, not implied
    expect(find.textContaining('15 EGP'), findsOneWidget);
    expect(find.textContaining('45 min'), findsOneWidget);
    expect(find.textContaining('4.1 km'), findsOneWidget);
    expect(find.text('View shop'), findsOneWidget);
    // the shop's name is the card's title, not the button's label
    expect(find.text('Abu Tarek Restaurant'), findsOneWidget);
  });

  testWidgets('a card with no distance says less, not blank', (tester) async {
    await _pump(tester, _vendor(distance: null));
    expect(find.textContaining('15 EGP'), findsOneWidget);
    expect(find.textContaining('km'), findsNothing);
    expect(find.textContaining('·'), findsOneWidget);
  });

  testWidgets('Arabic reads the fee with its unit and the button in Arabic', (
    tester,
  ) async {
    await _pump(tester, _vendor(), locale: const Locale('ar'));
    expect(find.textContaining('ج.م'), findsOneWidget);
    expect(find.text('اعرض المتجر'), findsOneWidget);
  });

  test('the unplaced note counts in real plural forms', () {
    final en = CatalogLocalizationsEn();
    expect(en.vendorMapUnplaced(1), '1 shop is not on the map yet');
    expect(en.vendorMapUnplaced(3), '3 shops are not on the map yet');
    final ar = CatalogLocalizationsAr();
    expect(ar.vendorMapUnplaced(1), contains('متجر واحد'));
    expect(ar.vendorMapUnplaced(2), contains('متجران'));
    expect(ar.vendorMapUnplaced(3), contains('3 متاجر'));
    expect(ar.vendorMapUnplaced(11), contains('11 متجرًا'));
  });
}
