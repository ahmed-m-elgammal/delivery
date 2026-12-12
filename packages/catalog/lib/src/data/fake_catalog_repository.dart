import 'package:core/core.dart';
import 'package:orders/orders.dart';

import '../domain/branch_hours.dart';
import '../domain/catalog_repository.dart';
import '../domain/home_data.dart';

import '../domain/cart_repository.dart';
import '../domain/item_options.dart';
import '../domain/item_pricing.dart';
import '../domain/product.dart';
import '../domain/promo.dart';
import '../domain/vendor.dart';
import '../domain/vendor_page_data.dart';

/// Fixture-backed repository until the catalog backend is wired.
/// Fixtures mirror wireframe 1-home so the screens render
/// exactly what Ali agreed to; simulates a short round trip so the
/// loading state is real.
/// Which customer the fixture home describes, so previews and tests
/// can show each home hero (tasks 5.1).
enum FakeCustomer {
  /// Has a live order and an order history (the default fixture).
  live,

  /// Has an order history but nothing in flight.
  returning,

  /// Never ordered.
  newcomer,
}

class FakeCatalogRepository implements CatalogRepository {
  const FakeCatalogRepository({this.customer = FakeCustomer.live});

  final FakeCustomer customer;

  static const _promos = [
    Promo(
      badgeEn: 'PROMO',
      badgeAr: 'عرض',
      titleEn: '20% off delivery',
      titleAr: 'خصم 20٪ على التوصيل',
      subtitleEn: 'Code JAYLAK20',
      subtitleAr: 'كود JAYLAK20',
      action: ApplyCodeAction('JAYLAK20'),
    ),
    Promo(
      badgeEn: 'FIRST',
      badgeAr: 'أول مرة',
      titleEn: 'Free delivery',
      titleAr: 'توصيل مجاني',
      subtitleEn: 'First order',
      subtitleAr: 'لأول طلب',
      action: OpenVendorAction('abu-tarek'),
    ),
  ];

  /// The cart fixture seeds from the same Abu Tarek fixture the home
  /// and vendor pages render, so previews never disagree.
  static const fixtureVendor = _abuTarek;

  /// Product lookup for the cart fixture (same menu the vendor page
  /// renders).
  static Product fixtureProduct(String id) =>
      _products.firstWhere((p) => p.id == id);

  static const _abuTarek = Vendor(
    id: 'abu-tarek',
    nameEn: 'Abu Tarek Restaurant',
    nameAr: 'مطعم أبو طارق',
    typeEn: 'Restaurant',
    typeAr: 'مطعم',
    typeCode: 'restaurant',
    etaMinMinutes: 25,
    etaMaxMinutes: 35,
    deliveryFeePiasters: 1500,
    status: VendorStatus.open,
    hoursLineEn: 'Open 9:00 AM - 11:00 PM',
    hoursLineAr: 'مفتوح 9:00 ص - 11:00 م',
    categoriesEn: ['Falafel', 'Grills', 'Tagines', 'Meals'],
    categoriesAr: ['فلافل', 'مشويات', 'طواجن', 'وجبات'],
    fleet: DeliveryFleet.vendor,
    recentOrders: 120,
    promoEn: '10% off the whole menu',
    promoAr: 'خصم 10% على المنيو كله',
    branchName: 'فرع المهندسين',
    branchAddress: '٥ شارع سوريا، المهندسين، الجيزة',
    branchPhones: ['+20223456789'],
  );

  static const _vendors = [
    _abuTarek,
    Vendor(
      id: 'zaghloul',
      nameEn: 'Zaghloul Market',
      nameAr: 'زغلول ماركت',
      typeEn: 'Market',
      typeAr: 'ماركت',
      typeCode: 'market',
      etaMinMinutes: 15,
      etaMaxMinutes: 25,
      deliveryFeePiasters: 1200,
      status: VendorStatus.busy,
      hoursLineEn: 'Open 9:00 AM - 11:00 PM',
      hoursLineAr: 'مفتوح 9:00 ص - 11:00 م',
      categoriesEn: ['Groceries', 'Produce', 'Household'],
      categoriesAr: ['بقالة', 'خضار وفاكهة', 'مستلزمات'],
      fleet: DeliveryFleet.marketak,
      recentOrders: 80,
      promoEn: 'Weekend deal',
      promoAr: 'عرض الأسبوع',
    ),
    Vendor(
      id: 'nour-bakery',
      nameEn: 'Nour Bakery',
      nameAr: 'مخبز نور',
      typeEn: 'Bakery',
      typeAr: 'مخبز',
      // a bakery is ready food in the merged tiles, not a market
      typeCode: 'restaurant',
      etaMinMinutes: 10,
      etaMaxMinutes: 20,
      deliveryFeePiasters: 1000,
      status: VendorStatus.closed,
      hoursLineEn: 'Opens 7:00 AM',
      hoursLineAr: 'يفتح 7:00 ص',
      categoriesEn: ['Bread', 'Pastries', 'Cakes'],
      categoriesAr: ['عيش', 'مخبوزات', 'تورت'],
      fleet: DeliveryFleet.marketak,
      recentOrders: 45,
      isNew: true,
    ),
  ];

  @override
  Future<HomeData> fetchHome() => Future.delayed(
    AppDuration.medium,
    () => HomeData(
      addressEn: 'El Salam St, Al Arish',
      addressAr: 'شارع السلام، العريش',
      cartItemCount: 2,
      activeOrder: customer != FakeCustomer.live
          ? null
          : ActiveOrderSummary(
              displayId: '1042',
              statusCode: 'preparing',
              vendorCount: 2,
              itemCount: 3,
              payment: PaymentMethod.cashOnDelivery,
            ),
      lastOrder: customer == FakeCustomer.newcomer
          ? null
          : LastOrderSummary(
              vendorNameEn: 'Abu Tarek',
              vendorNameAr: 'أبو طارق',
              itemCount: 2,
              totalPiasters: 9500,
              deliveredOn: DateTime(2025, 11, 12),
            ),
      promos: _promos,
      vendors: _vendors,
    ),
  );

  static const _sections = [
    MenuSection(id: 'popular', nameEn: 'Popular', nameAr: 'الأكثر طلبًا'),
    MenuSection(id: 'grills', nameEn: 'Grills', nameAr: 'مشاوي'),
    MenuSection(id: 'drinks', nameEn: 'Drinks', nameAr: 'مشروبات'),
    MenuSection(id: 'sides', nameEn: 'Sides', nameAr: 'أطباق جانبية'),
  ];

  static const _products = [
    Product(
      id: 'chicken-shawarma',
      nameEn: 'Chicken shawarma',
      nameAr: 'شاورما فراخ',
      sectionId: 'popular',
      pricePiasters: 7000,
      descriptionEn:
          'Marinated chicken, garlic sauce, pickles, in fresh baladi bread',
      descriptionAr: 'فراخ متبلة مع ثومية ومخلل في عيش بلدي',
    ),
    Product(
      id: 'mixed-grill',
      nameEn: 'Mixed grill plate',
      nameAr: 'طبق مشاوي مشكل',
      sectionId: 'grills',
      pricePiasters: 14000,
      descriptionEn:
          'Kofta, kebab and shish tawook with rice and grilled vegetables',
      descriptionAr: 'كفتة وكباب وشيش طاووق مع رز وخضار مشوي',
    ),
    Product(
      id: 'falafel',
      nameEn: 'Falafel sandwich',
      nameAr: 'ساندوتش فلافل',
      sectionId: 'popular',
      pricePiasters: 2500,
      descriptionEn: 'Crispy falafel with tahini and salad in baladi bread',
      descriptionAr: 'فلافل مقرمشة مع طحينة وسلطة في عيش بلدي',
      soldOut: true,
    ),
    Product(
      id: 'kofta',
      nameEn: 'Kofta plate',
      nameAr: 'طبق كفتة',
      sectionId: 'grills',
      pricePiasters: 12000,
      descriptionEn: 'Two kofta skewers with rice, salad and tahini',
      descriptionAr: 'سيخين كفتة مع رز وسلطة وطحينة',
    ),
    Product(
      id: 'grilled-chicken',
      nameEn: 'Grilled chicken',
      nameAr: 'فراخ مشوية',
      sectionId: 'grills',
      pricePiasters: 11000,
      descriptionEn: 'Half chicken grilled over charcoal with garlic sauce',
      descriptionAr: 'نص فرخة مشوية على الفحم مع ثومية',
    ),
    Product(
      id: 'tahini-salad',
      nameEn: 'Tahini salad',
      nameAr: 'سلطة طحينة',
      sectionId: 'sides',
      pricePiasters: 3500,
      descriptionEn: 'Tahini with lemon, garlic and chopped parsley',
      descriptionAr: 'طحينة باللمون والثوم وبقدونس مفروم',
    ),
    Product(
      id: 'pepsi',
      nameEn: 'Pepsi',
      nameAr: 'بيبسي',
      sectionId: 'drinks',
      pricePiasters: 1500,
      descriptionEn: 'Chilled 330ml can',
      descriptionAr: 'كانز 330 مل ساقع',
    ),
  ];

  @override
  Future<VendorPageData> fetchVendor(String vendorId) => Future.delayed(
    AppDuration.medium,
    () => const VendorPageData(
      vendor: _abuTarek,
      addressEn: 'El Salam St',
      addressAr: 'شارع السلام',
      phones: ['0100 123 4567'],
      sections: _sections,
      products: _products,
      // Sunday to Thursday the same, a late Friday, a normal Saturday: what a
      // restaurant week looks like, so the block reads as it will in the wild
      hours: [
        OpeningWindow(weekday: 0, opens: '09:00', closes: '23:00'),
        OpeningWindow(weekday: 1, opens: '09:00', closes: '23:00'),
        OpeningWindow(weekday: 2, opens: '09:00', closes: '23:00'),
        OpeningWindow(weekday: 3, opens: '09:00', closes: '23:00'),
        OpeningWindow(weekday: 4, opens: '09:00', closes: '23:00'),
        OpeningWindow(weekday: 5, opens: '14:00', closes: '23:00'),
        OpeningWindow(weekday: 6, opens: '09:00', closes: '23:00'),
      ],
    ),
  );
}

/// A shawarma sold with choices, for the item page's previews and tests: one
/// required single-answer group and one optional multi-answer group.
const previewShawarma = Product(
  id: 'chicken-shawarma-large',
  nameEn: 'Chicken shawarma - Large',
  nameAr: 'شاورما فراخ - كبير',
  sectionId: 'popular',
  pricePiasters: 7000,
  descriptionEn:
      'Marinated chicken, garlic sauce and pickles in fresh baladi bread, '
      'wrapped to order.',
  descriptionAr: 'فراخ متبلة مع ثومية ومخلل في عيش بلدي طازة، بتتعمل على الطلب.',
  optionGroups: [
    ItemOptionGroup(
      id: 'preview-bread',
      nameEn: 'Bread',
      nameAr: 'العيش',
      kind: ItemOptionKind.single,
      minSelect: 1,
      maxSelect: 1,
      options: [
        ItemOption(
          id: 'preview-baladi',
          nameEn: 'Baladi bread',
          nameAr: 'عيش بلدي',
          pricePiasters: 0,
        ),
        ItemOption(
          id: 'preview-saj',
          nameEn: 'Saj bread',
          nameAr: 'عيش صاج',
          pricePiasters: 500,
        ),
      ],
    ),
    ItemOptionGroup(
      id: 'preview-extras',
      nameEn: 'Extras',
      nameAr: 'إضافات',
      kind: ItemOptionKind.multiple,
      minSelect: 0,
      maxSelect: 3,
      options: [
        ItemOption(
          id: 'preview-cheese',
          nameEn: 'Extra cheese',
          nameAr: 'جبنة زيادة',
          pricePiasters: 700,
        ),
        ItemOption(
          id: 'preview-garlic',
          nameEn: 'Extra garlic sauce',
          nameAr: 'ثومية زيادة',
          pricePiasters: 300,
        ),
        ItemOption(
          id: 'preview-spicy',
          nameEn: 'Spicy',
          nameAr: 'حار',
          pricePiasters: 0,
        ),
        ItemOption(
          id: 'preview-pickles',
          nameEn: 'No pickles',
          nameAr: 'من غير مخلل',
          pricePiasters: 0,
        ),
      ],
    ),
  ],
);

/// A stand-in for `price_item_line` on a build with no backend: the variant's
/// price plus the chosen add-ons, times the quantity, and the same refusal the
/// server gives a required group with no answer.
///
/// It exists for the previews and the widget tests. The real pricing rules live
/// in the database (0163) and are tested there; nothing in the app uses this.
class PreviewPricing implements ItemPricing {
  const PreviewPricing({this.product = previewShawarma});

  final Product product;

  @override
  Future<ItemLinePrice> priceLine({
    required String variantId,
    List<String> optionIds = const [],
    int quantity = 1,
  }) async {
    final chosen = <ChosenOption>[];
    for (final group in product.optionGroups) {
      final mine = [
        for (final option in group.options)
          if (optionIds.contains(option.id)) option,
      ];
      if (mine.length < group.minSelect) {
        throw const ItemPriceFailure('price_item_line:group_min');
      }
      for (final option in mine) {
        chosen.add(
          ChosenOption(
            id: option.id,
            nameEn: option.nameEn,
            nameAr: option.nameAr,
            pricePiasters: option.pricePiasters,
          ),
        );
      }
    }
    final addOn = chosen.fold(0, (sum, option) => sum + option.pricePiasters);
    final unit = product.pricePiasters + addOn;
    return ItemLinePrice(
      unitPricePiasters: unit,
      basePricePiasters: product.pricePiasters,
      optionsTotalPiasters: addOn,
      options: chosen,
      quantity: quantity,
      lineTotalPiasters: unit * quantity,
    );
  }
}
