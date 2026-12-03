import 'package:core/core.dart';

import '../domain/catalog_repository.dart';
import '../domain/category.dart';
import '../domain/home_data.dart';
import '../domain/vendor.dart';

/// Fixture-backed repository until the catalog backend is wired.
/// Simulates a short round trip so the loading state is real.
class FakeCatalogRepository implements CatalogRepository {
  const FakeCatalogRepository();

  static const _categories = [
    Category(id: 'vegetables', nameEn: 'Vegetables', nameAr: 'خضروات'),
    Category(id: 'fruits', nameEn: 'Fruits', nameAr: 'فواكه'),
    Category(id: 'bakery', nameEn: 'Bakery', nameAr: 'مخبوزات'),
    Category(id: 'dairy', nameEn: 'Dairy & Eggs', nameAr: 'ألبان وبيض'),
    Category(id: 'drinks', nameEn: 'Drinks', nameAr: 'مشروبات'),
    Category(id: 'household', nameEn: 'Household', nameAr: 'مستلزمات البيت'),
  ];

  static const _vendors = [
    Vendor(
      id: 'souq-el-balad',
      nameEn: 'Souq El Balad',
      nameAr: 'سوق البلد',
      categoryId: 'vegetables',
      rating: 4.6,
      etaMinutes: 25,
      deliveryFee: 10,
    ),
    Vendor(
      id: 'green-basket',
      nameEn: 'Green Basket',
      nameAr: 'السلة الخضرا',
      categoryId: 'fruits',
      rating: 4.4,
      etaMinutes: 30,
      deliveryFee: 0,
    ),
    Vendor(
      id: 'cairo-mart',
      nameEn: 'Cairo Mart',
      nameAr: 'كايرو مارت',
      categoryId: 'household',
      rating: 4.8,
      etaMinutes: 35,
      deliveryFee: 15,
    ),
    Vendor(
      id: 'el-sham-bakery',
      nameEn: 'El Sham Bakery',
      nameAr: 'مخبز الشام',
      categoryId: 'bakery',
      rating: 4.7,
      etaMinutes: 20,
      deliveryFee: 5,
    ),
    Vendor(
      id: 'nile-dairy',
      nameEn: 'Nile Dairy',
      nameAr: 'ألبان النيل',
      categoryId: 'dairy',
      rating: 4.5,
      etaMinutes: 40,
      deliveryFee: 10,
    ),
  ];

  @override
  Future<HomeData> fetchHome() => Future.delayed(
        AppDuration.medium,
        () => const HomeData(
          addressEn: 'Maadi, Cairo',
          addressAr: 'المعادي، القاهرة',
          categories: _categories,
          vendors: _vendors,
        ),
      );
}
