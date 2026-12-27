import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/vendor_info_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The vendor card's address row, on the Arabic screen: a Latin address there
/// otherwise reverses. The card has no phone row since Ali's 27 Dec decision,
/// so there is no number here to keep in order.
void main() {
  testWidgets('in Arabic a Latin address keeps its own order', (
    tester,
  ) async {
    const data = VendorPageData(
      vendor: Vendor(
        id: 'v1',
        nameEn: 'Abu Tarek',
        nameAr: 'أبو طارق',
        typeEn: 'Restaurant',
        typeAr: 'مطعم',
        etaMinMinutes: 20,
        etaMaxMinutes: 35,
        deliveryFeePiasters: 1500,
        status: VendorStatus.open,
        hoursLineEn: 'Open now',
        hoursLineAr: 'مفتوح الآن',
        categoriesEn: ['Grill'],
        categoriesAr: ['مشويات'],
        fleet: DeliveryFleet.marketak,
      ),
      addressEn: '12 Nile St, Giza',
      addressAr: '12 Nile St, Giza',
      sections: [],
      products: [],
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          ...CatalogLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: const Scaffold(body: VendorInfoCard(data: data)),
      ),
    );
    expect(
      Directionality.of(tester.element(find.byType(VendorInfoCard))),
      TextDirection.rtl,
    );
    // the address is its own row and keeps its own left-to-right order inside
    // the Arabic card
    expect(
      tester.widget<Text>(find.text('12 Nile St, Giza')).textDirection,
      TextDirection.ltr,
    );
  });
}
