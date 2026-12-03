import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import 'vendor_view_model.dart';
import 'widgets/cart_bar.dart';
import 'widgets/menu_section_tabs.dart';
import 'widgets/product_card.dart';
import 'widgets/vendor_contact_buttons.dart';
import 'widgets/vendor_info_card.dart';

/// Vendor page matching the agreed wireframe (docs/wireframes/
/// 2-vendor.png): back and cart-badge header, cover photo, info card,
/// Call/WhatsApp, menu tabs, product grid, bottom cart bar.
class VendorScreen extends StatefulWidget {
  const VendorScreen({required this.vendorId, super.key, this.viewModel});

  final String vendorId;

  /// Test hook; null creates the default view model.
  final VendorViewModel? viewModel;

  @override
  State<VendorScreen> createState() => _VendorScreenState();
}

class _VendorScreenState extends State<VendorScreen> {
  late final VendorViewModel _vm =
      widget.viewModel ?? VendorViewModel(vendorId: widget.vendorId);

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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        leading: const BackButton(),
        actions: [
          ListenableBuilder(
            listenable: _vm,
            builder: (context, _) => AppBadge(
              count: _vm.cartItemCount,
              child: IconButton(
                onPressed: () {},
                icon: const Icon(
                  Icons.shopping_cart_outlined,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final data = _vm.data;
          if (_vm.failed) {
            return AppErrorState(message: l10n.loadError, onRetry: _vm.retry);
          }
          if (data == null) {
            return const Center(child: AppLoader());
          }
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            children: [
              Container(
                height: AppSize.vendorCover,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Center(
                  child: Icon(
                    Icons.photo_outlined,
                    size: AppIconSize.stateScreen,
                    color: AppColors.primary,
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -AppSpacing.lg),
                child: VendorInfoCard(data: data),
              ),
              const VendorContactButtons(),
              const SizedBox(height: AppSpacing.md),
              MenuSectionTabs(
                sections: data.sections,
                selectedId: _vm.selectedSectionId,
                onSelect: _vm.selectSection,
              ),
              const SizedBox(height: AppSpacing.md),
              if (_vm.products.isEmpty)
                AppEmptyState(
                  title: l10n.emptySectionTitle,
                  icon: Icons.restaurant_menu_outlined,
                  actionLabel: l10n.emptySectionAction,
                  onAction: () => _vm.selectSection(null),
                )
              else
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: AppSize.productCardAspect,
                children: [
                  for (final product in _vm.products)
                    ProductCard(
                      product: product,
                      onAdd: () => _vm.addToCart(product),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          );
        },
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => CartBar(
          itemCount: _vm.cartItemCount,
          totalPiasters: _vm.cartTotalPiasters,
        ),
      ),
    );
  }
}
