import 'package:core/core.dart';

import '../domain/catalog_repository.dart';
import '../domain/category.dart';
import '../domain/home_data.dart';
import '../domain/order.dart';
import '../domain/promo.dart';
import '../domain/vendor.dart';

/// Fixture-backed repository until the catalog backend is wired.
/// Fixtures mirror wireframe 1-home so the screen renders exactly what
/// Ali agreed to; simulates a short round trip so the loading state is
/// real.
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

  static const _vendors = [
    Vendor(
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
    ),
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
}
