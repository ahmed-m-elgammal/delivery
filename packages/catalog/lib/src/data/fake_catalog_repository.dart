import 'package:core/core.dart';

import '../domain/catalog_repository.dart';
import '../domain/category.dart';
import '../domain/home_data.dart';
import '../domain/order.dart';
import '../domain/orders_data.dart';
import '../domain/product.dart';
import '../domain/promo.dart';
import '../domain/vendor.dart';
import '../domain/vendor_page_data.dart';

/// Fixture-backed repository until the catalog backend is wired.
/// Fixtures mirror wireframes 1-home and 6-orders so the screens render
/// exactly what Ali agreed to; simulates a short round trip so the
/// loading state is real.
class FakeCatalogRepository implements CatalogRepository {
  const FakeCatalogRepository();

  static const _categories = [
    Category(id: 'restaurants', nameEn: 'Restaurants', nameAr: 'مطاعم'),
    Category(id: 'markets', nameEn: 'Markets', nameAr: 'أسواق'),
    Category(id: 'supermarkets', nameEn: 'Supermarkets', nameAr: 'سوبر ماركت'),
    Category(id: 'stores', nameEn: 'Stores', nameAr: 'محلات'),
  ];

  static const _promos = [
    Promo(
      badgeEn: 'PROMO',
      badgeAr: 'عرض',
      titleEn: '20% off delivery',
      titleAr: 'خصم ٢٠٪ على التوصيل',
      subtitleEn: 'Code JAYLAK20',
      subtitleAr: 'كود JAYLAK20',
    ),
    Promo(
      badgeEn: 'FIRST',
      badgeAr: 'أول مرة',
      titleEn: 'Free delivery',
      titleAr: 'توصيل مجاني',
      subtitleEn: 'First order',
      subtitleAr: 'لأول طلب',
    ),
  ];

  static const _abuTarek = Vendor(
    id: 'abu-tarek',
    nameEn: 'Abu Tarek Restaurant',
    nameAr: 'مطعم أبو طارق',
    typeEn: 'Restaurant',
    typeAr: 'مطعم',
    etaMinMinutes: 25,
    etaMaxMinutes: 35,
    deliveryFeePiasters: 1500,
    status: VendorStatus.open,
    hoursLineEn: 'Open 9:00 AM - 11:00 PM',
    hoursLineAr: 'مفتوح 9:00 ص - 11:00 م',
    categoriesEn: ['Falafel', 'Grills', 'Tagines', 'Meals'],
    categoriesAr: ['فلافل', 'مشويات', 'طواجن', 'وجبات'],
    fleet: DeliveryFleet.vendor,
    promoEn: '10% off the whole menu',
    promoAr: 'خصم 10% على المنيو كله',
  );

  static const _vendors = [
    _abuTarek,
    Vendor(
      id: 'zaghloul',
      nameEn: 'Zaghloul Market',
      nameAr: 'زغلول ماركت',
      typeEn: 'Market',
      typeAr: 'ماركت',
      etaMinMinutes: 15,
      etaMaxMinutes: 25,
      deliveryFeePiasters: 1200,
      status: VendorStatus.busy,
      hoursLineEn: 'Open 9:00 AM - 11:00 PM',
      hoursLineAr: 'مفتوح 9:00 ص - 11:00 م',
      categoriesEn: ['Groceries', 'Produce', 'Household'],
      categoriesAr: ['بقالة', 'خضار وفاكهة', 'مستلزمات'],
      fleet: DeliveryFleet.marketak,
      promoEn: 'Weekend deal',
      promoAr: 'عرض الأسبوع',
    ),
    Vendor(
      id: 'nour-bakery',
      nameEn: 'Nour Bakery',
      nameAr: 'مخبز نور',
      typeEn: 'Bakery',
      typeAr: 'مخبز',
      etaMinMinutes: 10,
      etaMaxMinutes: 20,
      deliveryFeePiasters: 1000,
      status: VendorStatus.closed,
      hoursLineEn: 'Opens 7:00 AM',
      hoursLineAr: 'يفتح 7:00 ص',
      categoriesEn: ['Bread', 'Pastries', 'Cakes'],
      categoriesAr: ['عيش', 'مخبوزات', 'تورت'],
      fleet: DeliveryFleet.marketak,
    ),
  ];

  @override
  Future<HomeData> fetchHome() => Future.delayed(
        AppDuration.medium,
        () => const HomeData(
          addressEn: 'El Salam St, Al Arish',
          addressAr: 'شارع السلام، العريش',
          cartItemCount: 2,
          activeOrder: ActiveOrderSummary(
            displayId: '1042',
            statusEn: 'Preparing',
            statusAr: 'قيد التحضير',
            vendorCount: 2,
            itemCount: 3,
            paymentEn: 'cash on delivery',
            paymentAr: 'الدفع عند الاستلام',
          ),
          lastOrder: LastOrderSummary(
            vendorNameEn: 'Abu Tarek',
            vendorNameAr: 'أبو طارق',
            itemCount: 2,
            totalPiasters: 9500,
            deliveredEn: '12 Nov',
            deliveredAr: '12 نوفمبر',
          ),
          promos: _promos,
          categories: _categories,
          vendors: _vendors,
        ),
      );

  @override
  Future<OrdersData> fetchOrders() => Future.delayed(
        AppDuration.medium,
        () => const OrdersData(
          activeOrder: ActiveOrderSummary(
            displayId: '1042',
            statusEn: 'On the way',
            statusAr: 'في الطريق',
            vendorCount: 2,
            itemCount: 3,
            paymentEn: 'cash on delivery',
            paymentAr: 'الدفع عند الاستلام',
            totalPiasters: 24125,
          ),
          pastOrders: [
            PastOrderSummary(
              vendorNameEn: 'Abu Tarek Restaurant',
              vendorNameAr: 'مطعم أبو طارق',
              dateEn: '28 Nov',
              dateAr: '28 نوفمبر',
              itemCount: 2,
              totalPiasters: 9500,
            ),
            PastOrderSummary(
              vendorNameEn: 'Zaghloul Market',
              vendorNameAr: 'زغلول ماركت',
              dateEn: '21 Nov',
              dateAr: '21 نوفمبر',
              itemCount: 5,
              totalPiasters: 24000,
            ),
            PastOrderSummary(
              vendorNameEn: 'Nour Bakery',
              vendorNameAr: 'مخبز نور',
              dateEn: '14 Nov',
              dateAr: '14 نوفمبر',
              itemCount: 3,
              totalPiasters: 6000,
              noteEn: '1 item was unavailable, refunded in cash',
              noteAr: 'منتج واحد كان مش متوفر، والفلوس اترجعت كاش',
            ),
            PastOrderSummary(
              vendorNameEn: 'Abu Tarek Restaurant',
              vendorNameAr: 'مطعم أبو طارق',
              dateEn: '9 Nov',
              dateAr: '9 نوفمبر',
              itemCount: 2,
              totalPiasters: 9500,
            ),
            PastOrderSummary(
              vendorNameEn: 'Zaghloul Market',
              vendorNameAr: 'زغلول ماركت',
              dateEn: '2 Nov',
              dateAr: '2 نوفمبر',
              itemCount: 4,
              totalPiasters: 18000,
            ),
          ],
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
      descriptionEn: 'Marinated chicken, garlic sauce, pickles, in fresh baladi bread',
      descriptionAr: 'فراخ متبلة مع ثومية ومخلل في عيش بلدي',
    ),
    Product(
      id: 'mixed-grill',
      nameEn: 'Mixed grill plate',
      nameAr: 'طبق مشاوي مشكل',
      sectionId: 'grills',
      pricePiasters: 14000,
      descriptionEn: 'Kofta, kebab and shish tawook with rice and grilled vegetables',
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
      descriptionAr: 'كانز ٣٣٠ مل ساقع',
    ),
  ];

  @override
  Future<VendorPageData> fetchVendor(String vendorId) => Future.delayed(
        AppDuration.medium,
        () => const VendorPageData(
          vendor: _abuTarek,
          addressEn: 'El Salam St',
          addressAr: 'شارع السلام',
          phone: '0100 123 4567',
          sections: _sections,
          products: _products,
        ),
      );
}
