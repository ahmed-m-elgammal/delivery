import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The checkout before the price lands: what every customer sees for the second
/// or two while `quote_cart` is on the wire, and what a customer whose price
/// read failed stays in for good.
///
/// It was never drawn in a test. Every preview and golden pumped a cart with a
/// quote already answered, so the unpriced layout - no items total, no fee, no
/// total, and the lines carrying the only prices on the screen - went out
/// unlooked at. QA reported a RenderFlex overflow from this state at 390dp with
/// two lines from two shops; whether or not that reproduces, the state itself
/// was undrawn, and a golden is what draws it.
///
/// Two shops on purpose: a second part adds a second shop heading and its own
/// lines, which is the widest a tile ever gets in this state.
const _firstShop = Vendor(
  id: 'v1',
  nameEn: 'Demo Kitchen',
  nameAr: 'ديمو كيتشن',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 2500,
  status: VendorStatus.open,
  hoursLineEn: 'Open now',
  hoursLineAr: 'مفتوح دلوقتي',
  categoriesEn: ['Grills'],
  categoriesAr: ['مشويات'],
  fleet: DeliveryFleet.marketak,
);

const _secondShop = Vendor(
  id: 'v2',
  nameEn: 'Pizza Corner',
  nameAr: 'بيتزا كورنر',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 25,
  etaMaxMinutes: 35,
  deliveryFeePiasters: 2500,
  status: VendorStatus.open,
  hoursLineEn: 'Open now',
  hoursLineAr: 'مفتوح دلوقتي',
  categoriesEn: ['Pizza'],
  categoriesAr: ['بيتزا'],
  fleet: DeliveryFleet.marketak,
);

const _shawarma = Product(
  id: 'p1',
  nameEn: 'Shawarma',
  nameAr: 'شاورما',
  sectionId: 's1',
  pricePiasters: 9500,
  descriptionEn: '',
  descriptionAr: '',
);

const _margherita = Product(
  id: 'p2',
  nameEn: 'Margherita',
  nameAr: 'مارغريتا',
  sectionId: 's1',
  pricePiasters: 14000,
  descriptionEn: '',
  descriptionAr: '',
);

/// One line from each shop, which is the shape QA pumped.
InMemoryCartRepository _twoShops() => InMemoryCartRepository(
  seed: const [
    CartVendorPart(
      vendor: _firstShop,
      lines: [CartLine(product: _shawarma, quantity: 1)],
    ),
    CartVendorPart(
      vendor: _secondShop,
      lines: [CartLine(product: _margherita, quantity: 2)],
    ),
  ],
);

void main() {
  setUpAll(loadBrandFonts);

  // 390 x 844 logical points: the width the report named
  const phone = Size(1170, 2532);

  Future<void> preview(WidgetTester tester, Locale locale, String name) async {
    await pumpCart(
      tester,
      locale,
      empty: false,
      size: phone,
      cart: _twoShops(),
      unpriced: true,
    );
    // the golden is what draws the state; this is what says it laid out. A
    // RenderFlex that overflowed is a layout error even when the picture looks
    // plausible, and a golden alone would record it happily.
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('checkout before the price lands, English, two shops', (
    tester,
  ) async {
    await preview(tester, const Locale('en'), 'checkout_unpriced_en');
  });

  testWidgets('checkout before the price lands, Arabic, two shops', (
    tester,
  ) async {
    await preview(tester, const Locale('ar'), 'checkout_unpriced_ar');
  });
}
