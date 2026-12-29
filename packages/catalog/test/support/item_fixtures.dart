import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// Fixtures for the item opened in place (flow 1.4): a shawarma sold with one
/// required single-answer group and one optional multiple-answer group, and a
/// stand-in for price_item_line that answers the shape the block asks for.
///
/// A stand-in for price_item_line: the base price plus 100 per choice, times
/// the quantity. It answers what the screen asks for without pretending to be
/// the server's pricing rules, which the SQL suite tests.
class FakeItemPricing implements ItemPricing {
  FakeItemPricing({this.refuse});

  /// When set, every call throws this code (group_min, option_unavailable...).
  final String? refuse;
  int calls = 0;

  /// When set, the next call waits on it, so a test can act inside the window
  /// where the server has not answered the new selection yet.
  Completer<void>? hold;

  @override
  Future<ItemLinePrice> priceLine({
    required String variantId,
    List<String> optionIds = const [],
    int quantity = 1,
    String? weightOptionId,
  }) async {
    calls++;
    final gate = hold;
    if (gate != null) {
      hold = null;
      await gate.future;
    }
    final code = refuse;
    if (code != null) throw ItemPriceFailure('price_item_line:$code');
    // the real resolver refuses a required group with no answer, which is how
    // the page knows to show "from" and keep Add disabled
    for (final group in testProduct.optionGroups) {
      final chosen = optionIds.where(
        (id) => group.options.any((option) => option.id == id),
      );
      if (chosen.length < group.minSelect) {
        throw const ItemPriceFailure('price_item_line:group_min');
      }
    }
    final unit = 10000 + 100 * optionIds.length;
    return ItemLinePrice(
      unitPricePiasters: unit,
      basePricePiasters: 10000,
      optionsTotalPiasters: 100 * optionIds.length,
      quantity: quantity,
      lineTotalPiasters: unit * quantity,
      options: [
        for (final id in optionIds)
          ChosenOption(
            id: id,
            nameEn: 'Cheese',
            nameAr: 'جبنة',
            pricePiasters: 100,
          ),
      ],
    );
  }
}

const testExtras = ItemOptionGroup(
  id: 'g-extras',
  nameEn: 'Extras',
  nameAr: 'إضافات',
  kind: ItemOptionKind.multiple,
  minSelect: 0,
  maxSelect: 2,
  options: [
    ItemOption(
      id: 'cheese',
      nameEn: 'Cheese',
      nameAr: 'جبنة',
      pricePiasters: 500,
    ),
    ItemOption(
      id: 'garlic',
      nameEn: 'Garlic',
      nameAr: 'تومية',
      pricePiasters: 300,
    ),
    ItemOption(id: 'spicy', nameEn: 'Spicy', nameAr: 'حار', pricePiasters: 200),
    ItemOption(
      id: 'off',
      nameEn: 'Sold out extra',
      nameAr: 'نفد',
      pricePiasters: 100,
      isAvailable: false,
    ),
  ],
);

const testCooking = ItemOptionGroup(
  id: 'g-cooking',
  nameEn: 'How it is cooked',
  nameAr: 'درجة التسوية',
  kind: ItemOptionKind.single,
  minSelect: 1,
  maxSelect: 1,
  options: [
    ItemOption(id: 'medium', nameEn: 'Medium', nameAr: 'وسط', pricePiasters: 0),
    ItemOption(
      id: 'well',
      nameEn: 'Well done',
      nameAr: 'مستوي',
      pricePiasters: 0,
    ),
  ],
);

const testVendor = Vendor(
  id: 'v1',
  nameEn: 'Abu Tarek',
  nameAr: 'أبو طارق',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 1500,
  status: VendorStatus.open,
  hoursLineEn: '',
  hoursLineAr: '',
  categoriesEn: [],
  categoriesAr: [],
  fleet: DeliveryFleet.marketak,
  recentOrders: 10,
);

const testProduct = Product(
  id: 'variant-large',
  nameEn: 'Shawarma - Large',
  nameAr: 'شاورما - كبير',
  sectionId: 'grills',
  pricePiasters: 10000,
  descriptionEn: 'Bread, chicken and garlic sauce',
  descriptionAr: 'خبز ودجاج وصوص ثوم',
  optionGroups: [testExtras, testCooking],
);

Widget hostItem({
  required InMemoryCartRepository cart,
  required FakeItemPricing pricing,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  locale: locale,
  theme: brandTestTheme(),
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(
    // the item opens in place inside the vendor's menu list (Ali: no item
    // page), so the block is hosted in a scroll view the way the list holds it
    body: SingleChildScrollView(
      child: ItemExpandedBlock(
        vendor: testVendor,
        product: testProduct,
        cartRepository: cart,
        pricing: pricing,
      ),
    ),
  ),
);

/// Pumps the item and lets the price answer land. Not pumpAndSettle: the add
/// button shows a spinner while it has no figure yet, and an indeterminate
/// spinner never settles.
Future<void> settleItem(WidgetTester tester) async {
  // a tall phone: the choices sit below the photo, and a sliver list only
  // builds what fits
  tester.view.physicalSize = const Size(1170, 4800);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 30));
}

