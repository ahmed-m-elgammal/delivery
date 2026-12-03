import 'category.dart';

import 'package:orders/orders.dart';

import 'promo.dart';
import 'vendor.dart';

/// Which single card leads the home screen (tasks 5.1).
enum HomeHeroKind { activeOrder, lastOrder, promo, none }

/// Vendors listed in the Popular and New sections.
const int homeSectionSize = 3;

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

  /// The one hero card: a live order first, then the last-order info
  /// card for a returning customer, then the first promo for a new
  /// customer (no orders yet). Order again is not on home (Ali
  /// 52366683).
  HomeHeroKind get hero {
    if (activeOrder != null) return HomeHeroKind.activeOrder;
    if (lastOrder != null) return HomeHeroKind.lastOrder;
    if (promos.isNotEmpty) return HomeHeroKind.promo;
    return HomeHeroKind.none;
  }

  /// Promos for the carousel under the hero: all of them, except the
  /// one already shown as the hero.
  List<Promo> get carouselPromos =>
      hero == HomeHeroKind.promo ? promos.skip(1).toList() : promos;

  /// Popular near you: most orders in the window first (Q-J). Vendors
  /// with no orders are left out. Closed vendors stay, dimmed.
  List<Vendor> get popularVendors {
    final ranked = vendors.where((v) => v.recentOrders > 0).toList()
      ..sort((a, b) => b.recentOrders.compareTo(a.recentOrders));
    return ranked.take(homeSectionSize).toList();
  }

  /// New vendors, in the order the backend sends them.
  List<Vendor> get newVendors =>
      vendors.where((v) => v.isNew).take(homeSectionSize).toList();

  /// Open now: every open or busy vendor, so home still lists the whole
  /// open catalog (busy counts as open, Ali 52401086). Not capped.
  List<Vendor> get openNowVendors => vendors.where((v) => !v.isClosed).toList();

  /// Address in the active locale.
  String address(String languageCode) =>
      languageCode == 'ar' ? addressAr : addressEn;
}
