import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import 'home_view_model.dart';
import 'orders_body.dart';
import 'vendor_screen.dart';
import 'widgets/active_order_card.dart';
import 'widgets/category_tiles.dart';
import 'widgets/home_header.dart';
import 'widgets/home_search_bar.dart';
import 'widgets/last_order_card.dart';
import 'widgets/promo_carousel.dart';
import 'widgets/section_header.dart';
import 'widgets/vendor_card.dart';

/// Customer home screen matching the agreed wireframe (docs/wireframes/
/// 1-home.png): cart is a header icon with a badge, three bottom tabs
/// (home, orders, profile). Non-home tabs show a placeholder until
/// their screens land (approved order, Telegram 52201666).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.viewModel});

  /// Test hook; null creates the default view model.
  final HomeViewModel? viewModel;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final HomeViewModel _vm = widget.viewModel ?? HomeViewModel();

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final tabs = [
      (Icons.home_outlined, Icons.home, l10n.navHome),
      (Icons.receipt_long_outlined, Icons.receipt_long, l10n.navOrders),
      (Icons.person_outline, Icons.person, l10n.navProfile),
    ];
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) => switch (_vm.selectedTab) {
                0 => _HomeBody(vm: _vm),
                1 => OrdersBody(onBrowse: () => _vm.selectTab(0)),
                _ => AppEmptyState(
                    title: l10n.comingSoon,
                    icon: tabs[_vm.selectedTab].$2,
                  ),
              },
        ),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => NavigationBar(
          selectedIndex: _vm.selectedTab,
          onDestinationSelected: _vm.selectTab,
          destinations: [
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
  const _HomeBody({required this.vm});

  final HomeViewModel vm;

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
    final activeOrder = data.activeOrder;
    final lastOrder = data.lastOrder;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        HomeHeader(
          address: data.address(languageCode),
          cartItemCount: data.cartItemCount,
        ),
        const SizedBox(height: AppSpacing.md),
        const HomeSearchBar(),
        if (activeOrder != null) ...[
          const SizedBox(height: AppSpacing.md),
          ActiveOrderCard(order: activeOrder),
        ],
        if (lastOrder != null) ...[
          const SizedBox(height: AppSpacing.md),
          LastOrderCard(order: lastOrder),
        ],
        const SizedBox(height: AppSpacing.md),
        PromoCarousel(promos: data.promos),
        const SizedBox(height: AppSpacing.md),
        CategoryTiles(categories: data.categories),
        const SizedBox(height: AppSpacing.md),
        SectionHeader(title: l10n.openNowTitle, action: l10n.seeAll),
        const SizedBox(height: AppSpacing.sm),
        for (final vendor in data.vendors) ...[
          VendorCard(
            vendor: vendor,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => VendorScreen(vendorId: vendor.id),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}
