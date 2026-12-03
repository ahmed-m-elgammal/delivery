import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import 'home_view_model.dart';
import 'widgets/categories_row.dart';
import 'widgets/home_header.dart';
import 'widgets/home_search_bar.dart';
import 'widgets/promo_banner.dart';
import 'widgets/vendor_card.dart';

/// Customer home screen with the bottom navigation shell. Only the
/// home tab has content so far; the other tabs show a placeholder
/// until cart, orders and profile land (approved order, Telegram
/// 52201666).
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
      (Icons.shopping_cart_outlined, Icons.shopping_cart, l10n.navCart),
      (Icons.receipt_long_outlined, Icons.receipt_long, l10n.navOrders),
      (Icons.person_outline, Icons.person, l10n.navProfile),
    ];
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) => _vm.selectedTab == 0
              ? _HomeBody(vm: _vm)
              : AppEmptyState(
                  title: l10n.comingSoon,
                  icon: tabs[_vm.selectedTab].$2,
                ),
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
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        HomeHeader(address: data.address(languageCode)),
        const SizedBox(height: AppSpacing.md),
        const HomeSearchBar(),
        const SizedBox(height: AppSpacing.md),
        Text(
          l10n.categoriesTitle,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: AppFontWeights.emphasis),
        ),
        const SizedBox(height: AppSpacing.sm),
        CategoriesRow(
          categories: vm.categories,
          selectedId: vm.selectedCategoryId,
          onSelect: vm.selectCategory,
        ),
        const SizedBox(height: AppSpacing.md),
        const PromoBanner(),
        const SizedBox(height: AppSpacing.md),
        Text(
          l10n.vendorsTitle,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: AppFontWeights.emphasis),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final vendor in vm.vendors) ...[
          VendorCard(vendor: vendor),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}
