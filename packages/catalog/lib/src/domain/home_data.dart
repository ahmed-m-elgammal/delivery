import 'category.dart';

import 'package:orders/orders.dart';

import 'promo.dart';
import 'vendor.dart';

/// Everything the home screen renders, in one fetch. Null active and
/// last orders mean the cards are hidden (new customer, nothing live).
class HomeData {
  const HomeData({
    required this.addressEn,
    required this.addressAr,
    required this.cartItemCount,
    required this.activeOrder,
    required this.lastOrder,
    required this.promos,
    required this.categories,
    required this.vendors,
  });

  final String addressEn;
  final String addressAr;

  /// Cart badge count on the header cart icon (wireframe 1-home).
  final int cartItemCount;

  final ActiveOrderSummary? activeOrder;
  final LastOrderSummary? lastOrder;
  final List<Promo> promos;
  final List<Category> categories;
  final List<Vendor> vendors;

  /// Address in the active locale.
  String address(String languageCode) =>
      languageCode == 'ar' ? addressAr : addressEn;
}
