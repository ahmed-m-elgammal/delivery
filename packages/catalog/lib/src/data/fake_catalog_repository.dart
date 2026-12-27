import 'package:core/core.dart';
import 'package:orders/orders.dart';

import '../domain/branch_hours.dart';
import '../domain/catalog_repository.dart';
import '../domain/home_data.dart';

import '../domain/product.dart';
import '../domain/promo.dart';
import '../domain/vendor.dart';
import '../domain/vendor_page_data.dart';
import 'catalog_mapper.dart';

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

class FakeCatalogRepository extends CatalogRepository {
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
  Future<HomeData> fetchHome({double? nearLat, double? nearLon}) =>
      Future.delayed(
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
      vendorKinds: CatalogMapper.vendorKinds(_vendorTypes, _vendors),
    ),
  );

  /// The `vendor_types` rows the fake backend serves, in the table's order.
  static const _vendorTypes = [
    {'code': 'restaurant', 'name': {'ar': 'مطعم', 'en': 'Restaurant'}},
    {'code': 'market', 'name': {'ar': 'ماركت', 'en': 'Market'}},
    {'code': 'supermarket', 'name': {'ar': 'سوبر ماركت', 'en': 'Supermarket'}},
    {'code': 'store', 'name': {'ar': 'محل', 'en': 'Store'}},
  ];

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
