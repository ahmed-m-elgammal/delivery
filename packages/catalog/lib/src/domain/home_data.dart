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

  /// The page's sections in the order home draws them, each one without the
  /// shops already listed above it.
  ///
  /// Ali, 26 Dec 2026, after a customer read: the same three shops appeared
  /// four times, because Popular and New were prefixes of Open now over one
  /// vendor list. New vendors is gone and the rest take turns, so a shop on
  /// offer at the top does not come back twice below it and every scroll
  /// brings a shop the customer has not seen on this page.
  ///
  /// Deals first, because the rail sits above the sections. The lists are the
  /// same ones the page always drew ([popularVendors], [openNowVendors],
  /// [closedNowVendors]); this only decides who has already been shown.
  HomeSections get sections => sectionsAt(DateTime.now());

  /// [sections] as of [at].
  ///
  /// The clock is a parameter because the page can sit on a phone for a long
  /// time: a rail drawn from a read taken before an offer ended would keep
  /// showing a claim that is no longer true, and this drops it on the next
  /// build. A test pins the instant instead of racing the wall clock.
  HomeSections sectionsAt(DateTime at) {
    final shown = <String>{};
    List<Vendor> fresh(List<Vendor> candidates) => [
      for (final vendor in candidates)
        if (shown.add(vendor.id)) vendor,
    ];
    return HomeSections(
      deals: fresh([
        for (final vendor in vendors)
          // the read already dropped anything that had ended when it ran; this
          // is the same rule for a page that has been open since
          if (vendor.hasOffer && vendor.offerEndsAt!.isAfter(at)) vendor,
      ]),
      popular: fresh(popularVendors),
      openNow: fresh(openNowVendors),
      closedNow: fresh(closedNowVendors),
    );
  }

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

/// The four blocks home draws under the header, in the order it draws them.
///
/// A value rather than four independent getters, because the sections are only
/// honest together: each one has to know what the ones above it already showed
/// (Ali, 26 Dec 2026). Empty is the normal state of [deals]: a catalog with no
/// live offer shows no rail at all.
class HomeSections {
  const HomeSections({
    required this.deals,
    required this.popular,
    required this.openNow,
    required this.closedNow,
  });

  /// Shops with a live approved offer; the deals rail, drawn above the rest.
  final List<Vendor> deals;

  final List<Vendor> popular;
  final List<Vendor> openNow;
  final List<Vendor> closedNow;

  /// Every shop the page will draw, in order, once each.
  List<Vendor> get all => [...deals, ...popular, ...openNow, ...closedNow];

  bool get isEmpty => all.isEmpty;
}
