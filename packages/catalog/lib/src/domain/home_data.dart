import 'package:orders/orders.dart';

import 'promo.dart';
import 'vendor.dart';
import 'vendor_kind.dart';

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
    required this.vendors,
    this.vendorKinds = const [],
  });

  final String addressEn;
  final String addressAr;

  /// Cart badge count on the header cart icon (wireframe 1-home).
  final int cartItemCount;

  final ActiveOrderSummary? activeOrder;
  final LastOrderSummary? lastOrder;
  final List<Promo> promos;
  final List<Vendor> vendors;

  /// Home's browse row: the vendor kinds that have at least one vendor open,
  /// in the backend table's own order. The read supplies it, so the row can
  /// never offer a kind with nothing behind it.
  final List<VendorKind> vendorKinds;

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

  /// The same home narrowed to one kind's vendors, or itself when no card is
  /// chosen. The row itself is read from every vendor, so narrowing the list
  /// never takes away the card that would undo it.
  /// The same home with the live extras filled in: the cart badge count and the
  /// two order cards. The vendor read cannot carry them - the cart and the
  /// orders are other modules' - so they arrive after it and land here, and the
  /// home draws its vendors first rather than waiting for them.
  HomeData withExtras({
    required int cartItemCount,
    required ActiveOrderSummary? activeOrder,
    required LastOrderSummary? lastOrder,
  }) => HomeData(
    addressEn: addressEn,
    addressAr: addressAr,
    cartItemCount: cartItemCount,
    activeOrder: activeOrder,
    lastOrder: lastOrder,
    promos: promos,
    vendors: vendors,
    vendorKinds: vendorKinds,
  );

  HomeData filteredTo(VendorKind? kind) {
    if (kind == null) return this;
    return HomeData(
      addressEn: addressEn,
      addressAr: addressAr,
      cartItemCount: cartItemCount,
      activeOrder: activeOrder,
      lastOrder: lastOrder,
      promos: promos,
      vendorKinds: vendorKinds,
      vendors: [
        for (final vendor in vendors)
          if (kind.covers(vendor)) vendor,
      ],
    );
  }

  /// Popular near you: most orders in the window first (Q-J), closed
  /// vendors last. Vendors with no orders are left out.
  List<Vendor> get popularVendors {
    final ranked = vendors.where((v) => v.recentOrders > 0).toList()
      ..sort((a, b) => b.recentOrders.compareTo(a.recentOrders));
    return openFirst(ranked).take(homeSectionSize).toList();
  }

  /// New vendors, in the order the backend sends them, closed last.
  List<Vendor> get newVendors =>
      openFirst(vendors.where((v) => v.isNew).toList())
          .take(homeSectionSize)
          .toList();

  /// Open now: every open or busy vendor, so home still lists the whole
  /// open catalog (busy counts as open, Ali 52401086). Not capped.
  List<Vendor> get openNowVendors => vendors.where((v) => !v.isClosed).toList();

  /// Closed now: every closed vendor, in the order the backend sends them.
  ///
  /// Its own section, and not a filter inside the open one, because a closed
  /// shop that is neither popular nor new used to appear nowhere at all: a
  /// customer could not find the shop, and the shop had no way to say it opens
  /// at seven. Popular and New still put closed shops last rather than drop
  /// them (Ali 84150019, point 4), so a shop can sit in two sections; Open now
  /// already lists a shop that Popular also holds.
  List<Vendor> get closedNowVendors =>
      vendors.where((v) => v.isClosed).toList();

  /// Address in the active locale.
  String address(String languageCode) =>
      languageCode == 'ar' ? addressAr : addressEn;

  /// Closed vendors sort to the bottom of a section (Ali 84150019, point 4),
  /// each half keeping the order it arrived in.
  static List<Vendor> openFirst(List<Vendor> vendors) => [
    for (final vendor in vendors)
      if (!vendor.isClosed) vendor,
    for (final vendor in vendors)
      if (vendor.isClosed) vendor,
  ];
}
