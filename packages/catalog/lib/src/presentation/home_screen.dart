import 'package:core/core.dart';
import 'package:location/location.dart';
import 'package:material_ui/material_ui.dart';

import 'widgets/tab_icon_with_dot.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import '../domain/cart_repository.dart';
import '../domain/item_pricing.dart';
import '../domain/catalog_repository.dart';
import '../domain/home_cache.dart';
import '../domain/dish_search_repository.dart';
import '../domain/recent_searches.dart';
import 'home_view_model.dart';
import 'offer_popup.dart';
import 'offer_popup_view_model.dart';
import 'home_body.dart';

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
    this.itemPricing,
    this.isGuest = false,
    this.onSignIn,
    this.onViewCart,
    this.onOrderAgain,
    this.onTrackOrder,
    this.onApplyPromoCode,
    this.offerPopup,
    this.profileTabBuilder,
    this.guestLegal,
    this.dishSearchRepository,
    this.onCall,
    this.onWhatsApp,
    this.addressLoader,
    this.addressPicker,
    this.addressPointLoader,
    this.mapCreditText,
    this.mapTilesUrl = MapEndpoints.tilesUrl,
    this.recentSearches,
    this.cache,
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

  /// The server's pricing seam for the item page (flow 1.4).
  final ItemPricing? itemPricing;

  /// Cart entry action; guests are routed to sign-in first.
  final VoidCallback? onViewCart;

  /// Order again from the Orders tab; the shell refills the cart.
  final void Function(PastOrderSummary order, VoidCallback openBrowse)?
  onOrderAgain;

  /// Dish search behind the search bar; null leaves the bar inert.
  final DishSearchRepository? dishSearchRepository;

  /// Where the search screen keeps the customer's last few words (idea 10).
  /// Null leaves its block out.
  final RecentSearches? recentSearches;

  /// Call action on the vendor page, with the branch's number; the
  /// composition root opens the dialer. Null leaves the button out.
  final ValueChanged<String>? onCall;

  /// WhatsApp action on the vendor page, with the branch's number; the
  /// composition root opens `wa.me`. Null leaves the button out.
  final ValueChanged<String>? onWhatsApp;

  /// The customer's saved address line. The catalog package owns no address
  /// source, so the composition root supplies this; null leaves the header to
  /// whatever the home data carries.
  final Future<String?> Function()? addressLoader;

  /// Opens the customer's saved addresses from the header and answers the
  /// line they picked (Ali 84150019 point 1). The composition root owns the
  /// sheet and the address book; null leaves the header a plain label.
  final Future<String?> Function()? addressPicker;

  /// The customer's default address point, read by the composition root for
  /// the map's distances. Null leaves the cards without a distance, which is
  /// what a build with no address point shows.
  final Future<LocationFix?> Function()? addressPointLoader;

  /// The OpenStreetMap credit line, from the location module's localization.
  /// Null leaves the header without its map toggle, which is what a build with
  /// no map should show.
  final String? mapCreditText;

  /// Uses the configured map archive unless an offline preview supplies one.
  final String mapTilesUrl;

  /// Where the last home read is kept, so a phone with no signal still shows the
  /// shops it saw this morning, with their age on screen (idea 11). Null leaves
  /// the offline screen as it was: an error and a retry.
  final HomeCache? cache;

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

  /// What the guest Profile tab shows under its sign-in prompt, built by the
  /// composition root (the rows live in the settings module). A guest cannot
  /// reach the Profile tab's own screen, so without this the legal documents
  /// are a sign-in away, and App Store review needs them a tap away for
  /// anyone in the app. Null leaves the tab as the prompt alone.
  final Widget? guestLegal;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final HomeViewModel _vm =
      widget.viewModel ??
      HomeViewModel(
        repository: widget.repository!,
        addressLoader: widget.addressLoader,
        addressPicker: widget.addressPicker,
        addressPointLoader: widget.addressPointLoader,
        cache: widget.cache,
      );

  /// Dispose only a self-created view model, never an injected one.
  late final bool _ownsVm = widget.viewModel == null;

  /// The Orders tab's view model, held here rather than only inside the tab:
  /// the tab's dot has to be readable before the tab is ever opened, and the
  /// tab body takes this same instance so both read one copy of the orders.
  /// Null for a guest, who has no orders to read.
  late final OrdersViewModel? _ordersVm =
      widget.ordersRepository == null || widget.isGuest
      ? null
      : OrdersViewModel(repository: widget.ordersRepository!);

  @override
  void initState() {
    super.initState();
    _vm.load();
    // the dot needs the orders read even if the tab is never opened
    _ordersVm?.load();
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
    _ordersVm?.dispose();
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
    // (icon, selected icon, label, whether this tab carries the live-order
    // dot). The flag is on the record rather than a label comparison, so a
    // second destination that happens to use the same word cannot inherit it.
    final tabs = [
      (Icons.receipt_long_outlined, Icons.receipt_long, l10n.navOrders, true),
      (Icons.person_outline, Icons.person, l10n.navProfile, false),
    ];
    return Scaffold(
      backgroundColor: AppColors.background,
      // AppTabSwitcher keeps every tab's state (and its view model)
      // alive across switches, like the IndexedStack it replaces, and
      // cross-fades the new tab in instead of cutting; the old switch
      // destroyed and refetched Orders on every tap (perf audit
      // finding 2).
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) => AppTabSwitcher(
            index: _vm.selectedTab,
            children: [
              HomeBody(
                vm: _vm,
                repository: widget.repository!,
                cartRepository: widget.cartRepository,
                itemPricing: widget.itemPricing,
                onViewCart: widget.onViewCart,
                onTrackOrder: widget.onTrackOrder,
                onApplyPromoCode: widget.onApplyPromoCode,
                dishSearchRepository: widget.dishSearchRepository,
                recentSearches: widget.recentSearches,
                onCall: widget.onCall,
                onWhatsApp: widget.onWhatsApp,
                customerPoint: _vm.customerPoint,
                mapCreditText: widget.mapCreditText,
                mapTilesUrl: widget.mapTilesUrl,
              ),
              OrdersBody(
                repository: widget.ordersRepository,
                viewModel: _ordersVm,
                isGuest: widget.isGuest,
                onSignIn: widget.onSignIn,
                onBrowse: () => _vm.selectTab(0),
                onTrack: widget.onTrackOrder,
                onOrderAgain: widget.onOrderAgain == null
                    ? null
                    : (order) =>
                          widget.onOrderAgain!(order, () => _vm.selectTab(0)),
              ),
              if (widget.isGuest)
                Column(
                  children: [
                    Expanded(
                      child: AppEmptyState(
                        title: l10n.guestProfileTitle,
                        message: l10n.guestProfileMessage,
                        actionLabel: l10n.signIn,
                        onAction: widget.onSignIn,
                      ),
                    ),
                    if (widget.guestLegal != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          AppSpacing.md,
                        ),
                        child: widget.guestLegal!,
                      ),
                  ],
                )
              else
                widget.profileTabBuilder?.call(() => _vm.selectTab(1)) ??
                    AppEmptyState(title: l10n.comingSoon),
            ],
          ),
        ),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: Listenable.merge([_vm, ?_ordersVm]),
        // Ali 84153689: the labels sat in Material's quiet grey. Stated here
        // rather than in the app theme, because the rider shell's own bar is
        // reviewed on its own frames: the selected tab reads as the brand and
        // the other two as body text, both from the theme's label style.
        builder: (context, _) => NavigationBarTheme(
          data: NavigationBarThemeData(
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) =>
                  (Theme.of(context).textTheme.labelMedium ?? const TextStyle())
                      .copyWith(
                        color: states.contains(WidgetState.selected)
                            ? AppColors.primary
                            : AppColors.textPrimary,
                      ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _vm.selectedTab,
            onDestinationSelected: (index) {
              if (index != _vm.selectedTab) AppHaptic.selection.fire();
              _vm.selectTab(index);
            },
            destinations: [
              NavigationDestination(
                icon: brandMark(AppColors.textSecondary),
                selectedIcon: brandMark(AppColors.onPrimary),
                label: l10n.navHome,
              ),
              for (final (icon, selectedIcon, label, carriesDot) in tabs)
                NavigationDestination(
                  // idea 9: the Orders tab says a bag is moving without being
                  // opened, read from the orders module's own live order (the
                  // home read carries none in production). Only the unselected
                  // tab is marked: on the selected tab the dot sits on the pill
                  // at about 1.2:1 against it and reads as a smudge, and the
                  // list in front of the customer already says the same thing.
                  icon: TabIconWithDot(
                    icon: icon,
                    live: carriesDot && (_ordersVm?.hasActiveOrder ?? false),
                    l10n: l10n,
                  ),
                  selectedIcon: Icon(selectedIcon),
                  label: label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
