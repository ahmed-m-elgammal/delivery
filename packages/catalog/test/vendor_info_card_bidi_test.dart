import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/vendor_info_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The vendor card's address and phone rows, on the Arabic screen. A Latin
/// address there otherwise reverses, and the phone number jumps with it.
void main() {
  testWidgets('in Arabic a Latin address and phone keep their own order', (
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
      phones: ['0100 123 4567'],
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
    // the address and the number are their own rows now, and each keeps its
    // own left-to-right order inside the Arabic card
    expect(
      tester.widget<Text>(find.text('12 Nile St, Giza')).textDirection,
      TextDirection.ltr,
    );
    expect(
      tester.widget<Text>(find.text('0100 123 4567')).textDirection,
      TextDirection.ltr,
    );
  });
}
