import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/promo.dart';
import 'home_promo_tap.dart';
import 'home_view_model.dart';
import 'offer_popup.dart';
import 'offer_popup_view_model.dart';
import 'vendor_screen.dart';
import 'widgets/category_tiles.dart';
import 'widgets/home_header.dart';
import 'widgets/home_hero.dart';
import 'widgets/home_search_bar.dart';
import 'widgets/promo_carousel.dart';
import 'widgets/vendor_section.dart';

/// Customer home screen matching the agreed wireframe (docs/wireframes/
/// 1-home.png): cart is a header icon with a badge, three bottom tabs
/// (home, orders, profile). Non-home tabs show a placeholder until
/// their screens land (approved order, Telegram 52201666).
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.repository,
    this.ordersRepository,
    this.viewModel,
    this.cartRepository,
    this.isGuest = false,
    this.onSignIn,
    this.onViewCart,
    this.onOrderAgain,
    this.onTrackOrder,
    this.onApplyPromoCode,
    this.offerPopup,
    this.profileTabBuilder,
  }) : assert(
         repository != null || viewModel != null,
         'pass a repository, or a view model in tests',
       );

  /// Data source threaded to the tab bodies and the vendor page. The
  /// composition root injects it (perf audit 6: no hidden defaults).
  final CatalogRepository? repository;

  /// Data source for the orders tab (OrdersRepository moved to
  /// packages/orders in the A1 extraction); the composition root
  /// passes the same implementation.
  final OrdersRepository? ordersRepository;

  /// Test hook; null creates the default view model.
  final HomeViewModel? viewModel;

  /// Guest session (Ali 52467270): browsing stays open, Orders and
  /// Profile show a sign-in prompt instead of their content.
  final bool isGuest;

  /// Sign-in prompt action; the composition root routes to login.
  final VoidCallback? onSignIn;

  /// Cart seam threaded to the vendor page (A11); the composition
  /// root owns the shared instance. Required with [repository].
  final CartRepository? cartRepository;

  /// Cart entry action; guests are routed to sign-in first.
  final VoidCallback? onViewCart;

  /// Order again from the Orders tab; the shell refills the cart.
  final void Function(PastOrderSummary order)? onOrderAgain;

  /// Track action on the in-flight order cards (home and orders
  /// tab); the composition root pushes the tracking screen (tasks
  /// 5.12). Guests never see it: their orders tab is a sign-in
  /// prompt and guests have no orders.
  final VoidCallback? onTrackOrder;

  /// A promo with a code was tapped (tasks 5.3). The composition root
  /// holds the code for the cart (guests go to sign-in first) and the
  /// cart applies it.
  final ValueChanged<String>? onApplyPromoCode;

  /// Newest live offer shown once over the home screen; null shows none
  /// (demo build). The composition root owns the shared instance.
  final OfferPopupViewModel? offerPopup;

  /// The signed-in customer's Profile tab, built by the composition root
  /// (the profile screen lives in another module). It gets a callback that
  /// switches to the Orders tab. Null keeps the placeholder.
  final Widget Function(VoidCallback openOrders)? profileTabBuilder;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final HomeViewModel _vm =
      widget.viewModel ?? HomeViewModel(repository: widget.repository!);

  /// Dispose only a self-created view model, never an injected one.
  late final bool _ownsVm = widget.viewModel == null;

  @override
  void initState() {
    super.initState();
    _vm.load();
    final offers = widget.offerPopup;
    if (offers != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => showOfferPopup(
          context,
          offers,
          onApplyCode: widget.onApplyPromoCode,
        ),
      );
    }
  }

  @override
  void dispose() {
    if (_ownsVm) _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    // Ali 52472429: the Home tab icon is the Speed M brand mark
    // (Talabat-style brand home tab), tinted like any nav icon.
    Widget brandMark(Color color) => Image.asset(
      'assets/brand/marketak_mark.png',
      package: 'shared_ui',
      width: AppIconSize.headerAction,
      height: AppIconSize.headerAction,
      color: color,
    );
    final tabs = [
      (Icons.receipt_long_outlined, Icons.receipt_long, l10n.navOrders),
      (Icons.person_outline, Icons.person, l10n.navProfile),
    ];
    return Scaffold(
      backgroundColor: AppColors.background,
      // IndexedStack keeps every tab's state (and its view model)
      // alive across switches; the old switch destroyed and refetched
      // Orders on every tap (perf audit finding 2).
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) => IndexedStack(
            index: _vm.selectedTab,
            children: [
              _HomeBody(
                vm: _vm,
                repository: widget.repository!,
                cartRepository: widget.cartRepository,
                onViewCart: widget.onViewCart,
                onTrackOrder: widget.onTrackOrder,
                onApplyPromoCode: widget.onApplyPromoCode,
              ),
              OrdersBody(
                repository: widget.ordersRepository,
                isGuest: widget.isGuest,
                onSignIn: widget.onSignIn,
                onBrowse: () => _vm.selectTab(0),
                onTrack: widget.onTrackOrder,
                onOrderAgain: widget.onOrderAgain,
              ),
              if (widget.isGuest)
                AppEmptyState(
                  title: l10n.guestProfileTitle,
                  icon: tabs[1].$2,
                  message: l10n.guestProfileMessage,
                  actionLabel: l10n.signIn,
                  onAction: widget.onSignIn,
                )
              else
                widget.profileTabBuilder?.call(() => _vm.selectTab(1)) ??
                    AppEmptyState(title: l10n.comingSoon, icon: tabs[1].$2),
            ],
          ),
        ),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => NavigationBar(
          selectedIndex: _vm.selectedTab,
          onDestinationSelected: _vm.selectTab,
          destinations: [
            NavigationDestination(
              icon: brandMark(AppColors.textSecondary),
              selectedIcon: brandMark(AppColors.onPrimary),
              label: l10n.navHome,
            ),
            for (final (icon, selectedIcon, label) in tabs)
              NavigationDestination(
                icon: Icon(icon),
                selectedIcon: Icon(selectedIcon),
                label: label,
              ),
          ],
        ),
      ),
    );
  }
}

class _HomeBody extends StatelessWidget {
  const _HomeBody({
    required this.vm,
    required this.repository,
    this.cartRepository,
    this.onViewCart,
    this.onTrackOrder,
    this.onApplyPromoCode,
  });

  final HomeViewModel vm;

  /// Threaded to the vendor page on card tap.
  final CatalogRepository repository;

  /// Cart seam threaded to the vendor page (A11).
  final CartRepository? cartRepository;

  /// Cart entry action, threaded to the header cart and the vendor
  /// page; guests are routed to sign-in first (Ali 52467270).
  final VoidCallback? onViewCart;

  /// Track action on the active order card (tasks 5.12).
  final VoidCallback? onTrackOrder;

  /// Code promo tapped; see [HomeScreen.onApplyPromoCode].
  final ValueChanged<String>? onApplyPromoCode;

  void _openVendor(BuildContext context, String vendorId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VendorScreen(
          vendorId: vendorId,
          repository: repository,
          cartRepository: cartRepository,
          onViewCart: onViewCart,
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
      return AppErrorState(message: l10n.loadError, onRetry: vm.retry);
    }
    if (data == null) {
      return const Center(child: AppLoader());
    }
    final languageCode = Localizations.localeOf(context).languageCode;
    // CustomScrollView + a lazy SliverList for the vendor section:
    // cards build on scroll, not eagerly (perf audit finding 3).
    // AppContentWidth caps the column on tablets (Ali 52780749).
    return AppContentWidth(
      child: CustomScrollView(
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
                  HomeHeader(
                    address: data.address(languageCode),
                    cartItemCount: data.cartItemCount,
                    onCartTap: onViewCart,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const HomeSearchBar(),
                  HomeHero(
                    data: data,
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
                  CategoryTiles(categories: data.categories),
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
            // each section holds at most homeSectionSize cards, so a plain
            // column is cheap (the old lazy list held every vendor)
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  for (final (title, vendors) in [
                    (l10n.popularTitle, data.popularVendors),
                    (l10n.newVendorsTitle, data.newVendors),
                    (l10n.openNowTitle, data.openNowVendors),
                  ])
                    VendorSection(
                      title: title,
                      seeAll: l10n.seeAll,
                      vendors: vendors,
                      onVendorTap: (vendor) => _openVendor(context, vendor.id),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
