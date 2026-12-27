import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/dish_search_repository.dart';
import '../domain/item_pricing.dart';
import '../domain/recent_searches.dart';
import '../domain/promo.dart';
import '../domain/home_data.dart';
import 'home_promo_tap.dart';
import 'home_view_model.dart';
import 'search_screen.dart';
import 'vendor_map_body.dart';
import 'vendor_screen.dart';
import 'widgets/home_header.dart';
import 'widgets/home_hero.dart';
import 'widgets/home_search_bar.dart';
import 'widgets/home_skeleton.dart';
import 'widgets/promo_carousel.dart';
import 'widgets/vendor_kind_cards.dart';
import 'widgets/vendor_section.dart';

/// The Home tab: header, search bar, hero, promos and vendor sections.
class HomeBody extends StatelessWidget {
  const HomeBody({
    super.key,
    required this.vm,
    required this.repository,
    this.cartRepository,
    this.onViewCart,
    this.onTrackOrder,
    this.onApplyPromoCode,
    this.dishSearchRepository,
    this.recentSearches,
    this.onCall,
    this.onWhatsApp,
    this.itemPricing,
    this.customerPoint,
    this.mapCreditText,
    this.mapTilesUrl = MapEndpoints.tilesUrl,
  });

  final HomeViewModel vm;

  final DishSearchRepository? dishSearchRepository;

  /// Threaded to the search screen, which keeps the last few words there.
  final RecentSearches? recentSearches;

  /// Threaded to the vendor page on card tap.
  final CatalogRepository repository;

  /// Cart seam threaded to the vendor page (A11).
  final CartRepository? cartRepository;

  /// The server's pricing seam, threaded to the vendor page and from there to
  /// the item page (flow 1.4).
  final ItemPricing? itemPricing;

  /// Cart entry action, threaded to the header cart and the vendor
  /// page; guests are routed to sign-in first (Ali 52467270).
  final VoidCallback? onViewCart;

  /// Track action on the active order card (tasks 5.12).
  final VoidCallback? onTrackOrder;

  /// Code promo tapped; see [HomeScreen.onApplyPromoCode].
  final ValueChanged<String>? onApplyPromoCode;

  /// Call action on the vendor page; see [HomeScreen.onCall].
  final ValueChanged<String>? onCall;

  /// WhatsApp action on the vendor page; see [HomeScreen.onWhatsApp].
  final ValueChanged<String>? onWhatsApp;

  /// The customer's own point, for the map's distances. Null opens the map on
  /// the nearest shop and shows no distances, which is the honest picture when
  /// nothing knows where the customer is.
  final LocationFix? customerPoint;

  /// The OpenStreetMap credit the map must show, from the app's own
  /// localization (the location module owns that string). Null means no map is
  /// offered at all: a map without its licence line is not one we may draw, and
  /// a toggle that opens nothing is worse than no toggle.
  final String? mapCreditText;
  final String mapTilesUrl;

  void _openSearch(BuildContext context) {
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => SearchScreen(
          repository: dishSearchRepository!,
          vendors: vm.searchVendors,
          cart: cartRepository?.cart,
          onViewCart: onViewCart,
          onOpenVendor: (id) => _openVendor(context, id),
          recent: recentSearches,
        ),
      ),
    );
  }

  void _openVendor(BuildContext context, String vendorId) {
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => VendorScreen(
          vendorId: vendorId,
          repository: repository,
          cartRepository: cartRepository,
          onViewCart: onViewCart,
          onCall: onCall,
          onWhatsApp: onWhatsApp,
          pricing: itemPricing,
        ),
      ),
    );
  }

  VoidCallback? _promoTap(BuildContext context, Promo promo) => promoTapFor(
    context,
    promo,
    onApplyCode: onApplyPromoCode,
    onOpenVendor: (id) => _openVendor(context, id),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final data = vm.data;
    if (vm.failed) {
      return AppErrorState(
        message: vm.offline ? l10n.offlineError : l10n.loadError,
        art: vm.offline ? AppStateArt.offline : AppStateArt.error,
        retryLabel: l10n.retry,
        onRetry: vm.retry,
      );
    }
    // the real layout in placeholder shape (tasks 5.21), held back so a fast
    // load never flashes it
    return AppSkeletonGate(
      loading: data == null,
      skeleton: const HomeSkeleton(),
      builder: (context) => _home(context, l10n, data!),
    );
  }

  Widget _home(BuildContext context, CatalogLocalizations l10n, HomeData data) {
    // The list and the map are the same vendors from the same read. The list
    // stays mounted behind the map, so coming back lands where it left off
    // instead of at the top; the map is built only once it is first opened, so
    // a customer who never taps the toggle never fetches the archive.
    return IndexedStack(
      index: vm.showMap ? 1 : 0,
      children: [
        _list(context, l10n, data),
        if (vm.mapOpened && mapCreditText != null)
          Column(
            children: [
              AppContentWidth(
                fillHeight: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: _header(context, data),
                ),
              ),
              Expanded(
                child: VendorMapBody(
                  repository: repository,
                  creditText: mapCreditText!,
                  tilesUrl: mapTilesUrl,
                  customerPoint: customerPoint,
                  onOpenVendor: (id) => _openVendor(context, id),
                ),
              ),
            ],
          )
        else
          const SizedBox.shrink(),
      ],
    );
  }

  Widget _header(BuildContext context, HomeData data) => HomeHeader(
    address:
        vm.addressLine ??
        data.address(Localizations.localeOf(context).languageCode),
    cartItemCount: data.cartItemCount,
    cart: cartRepository?.cart,
    onCartTap: onViewCart,
    onAddressTap: vm.canChangeAddress ? () => vm.changeAddress() : null,
    showMap: vm.showMap,
    onToggleMap: mapCreditText == null ? null : vm.toggleMap,
  );

  Widget _list(BuildContext context, CatalogLocalizations l10n, HomeData data) {
    // CustomScrollView + a lazy SliverList for the vendor section:
    // cards build on scroll, not eagerly (perf audit finding 3).
    // AppContentWidth caps the column on tablets (Ali 52780749).
    return AppContentWidth(
      child: AppRefreshIndicator(
        onRefresh: () => _refresh(context, l10n),
        child: CustomScrollView(
          // a home shorter than the screen must still accept the pull
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  0,
                ),
                child: Column(
                  children: [
                    _header(context, data),
                    if (vm.showingStale) ...[
                      const SizedBox(height: AppSpacing.md),
                      AppStaleBanner(
                        message: _staleMessage(l10n, vm.staleAt!),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    HomeSearchBar(
                      onTap: dishSearchRepository == null
                          ? null
                          : () => _openSearch(context),
                    ),
                    HomeHero(
                      data: data,
                      // while the orders read is open the hero keeps its space:
                      // the card that lands is taller than nothing, and the
                      // list moving under the customer's thumb after the first
                      // frame is the kind of jump nobody can undo
                      pending: !vm.ordersSettled,
                      onTrackOrder: onTrackOrder,
                      promoTap: (promo) => _promoTap(context, promo),
                    ),
                    if (data.carouselPromos.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      PromoCarousel(
                        promos: data.carouselPromos,
                        promoTap: (promo) => _promoTap(context, promo),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    VendorKindCards(
                      kinds: vm.vendorKinds,
                      selected: vm.selectedKind,
                      onTap: vm.selectKind,
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              // Popular and New hold at most homeSectionSize cards each, so a
              // plain column is cheap (the old lazy list held every vendor).
              // Open now and Closed now list every vendor they match, which is
              // what the phone already did for Open now.
              sliver: SliverToBoxAdapter(
                child: Column(
                  children: [
                    for (final (title, vendors) in [
                      (l10n.popularTitle, data.popularVendors),
                      (l10n.newVendorsTitle, data.newVendors),
                      (
                        vm.showingStale
                            ? l10n.openWhenLastCheckedTitle
                            : l10n.openNowTitle,
                        data.openNowVendors,
                      ),
                      // a live closed shop keeps its place on home and says it
                      // is closed, instead of vanishing until it opens again
                      (
                        vm.showingStale
                            ? l10n.closedWhenLastCheckedTitle
                            : l10n.closedNowTitle,
                        data.closedNowVendors,
                      ),
                    ])
                      VendorSection(
                        title: title,
                        vendors: vendors,
                        onVendorTap: (vendor) =>
                            _openVendor(context, vendor.id),
                        // with no signal, the cached status is no longer live
                        // and only the call action remains useful (idea 11)
                        onCall: vm.showingStale ? onCall : null,
                        showLiveStatus: !vm.showingStale,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The banner over shops that came from the phone rather than from a read
  /// that just landed: how old they are, and that a price may have moved.
  String _staleMessage(CatalogLocalizations l10n, DateTime at) {
    final age = DateTime.now().toUtc().difference(at.toUtc());
    final ageText = age.inHours >= 1
        ? l10n.homeStaleAgeHours(age.inHours)
        : l10n.homeStaleAgeMinutes(age.inMinutes < 1 ? 1 : age.inMinutes);
    return l10n.homeStaleBanner(ageText);
  }

  /// Pull to refresh: re-read the home data in place, and say so once when
  /// the read failed instead of leaving the customer guessing.
  Future<void> _refresh(BuildContext context, CatalogLocalizations l10n) async {
    final refreshed = await vm.refresh();
    if (!refreshed && context.mounted) {
      AppSnackBar.show(context, l10n.loadError, isError: true);
    }
  }
}
