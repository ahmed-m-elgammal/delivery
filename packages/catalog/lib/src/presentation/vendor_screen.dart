import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import 'vendor_view_model.dart';
import 'widgets/cart_bar.dart';
import 'widgets/menu_item_row.dart';
import 'widgets/menu_section_chips.dart';
import 'widgets/vendor_contact_buttons.dart';
import 'widgets/vendor_info_card.dart';

/// Vendor page, v2 after Ali 52413705's reference: full-bleed cover
/// with back and cart overlay buttons, info card overlapping the
/// cover, Call/WhatsApp (wireframe 2-vendor), section chips, and menu
/// items as full-width rows grouped under section headers. The bottom
/// cart bar stays. No rating tile; the promo progress bar waits for
/// real promo logic.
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
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final data = _vm.data;
          if (_vm.failed) {
            return SafeArea(
              child: AppErrorState(
                message: l10n.loadError,
                onRetry: _vm.retry,
              ),
            );
          }
          if (data == null) {
            return const Center(child: AppLoader());
          }
          return MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _CoverHeader(cartItemCount: _vm.cartItemCount),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Transform.translate(
                    offset: const Offset(0, -AppSpacing.lg),
                    child: VendorInfoCard(data: data),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: VendorContactButtons(),
                ),
                const SizedBox(height: AppSpacing.md),
                MenuSectionChips(
                  sections: data.sections,
                  selectedId: _vm.selectedSectionId,
                  onSelect: _vm.selectSection,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_vm.products.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: AppEmptyState(
                      title: l10n.emptySectionTitle,
                      icon: Icons.restaurant_menu_outlined,
                      actionLabel: l10n.emptySectionAction,
                      onAction: () => _vm.selectSection(null),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: _MenuList(vm: _vm),
                  ),
                const SizedBox(height: AppSpacing.md),
              ],
            ),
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

/// Full-bleed cover with circular white overlay buttons: back on the
/// start side, the cart with its badge on the end side.
class _CoverHeader extends StatelessWidget {
  const _CoverHeader({required this.cartItemCount});

  final int cartItemCount;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSize.vendorCover,
      child: Stack(
        children: [
          const Positioned.fill(
            child: ColoredBox(
              color: AppColors.primarySoft,
              child: Center(
                child: Icon(
                  Icons.photo_outlined,
                  size: AppIconSize.stateScreen,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  _OverlayButton(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const Spacer(),
                  AppBadge(
                    count: cartItemCount,
                    child: _OverlayButton(
                      icon: Icons.shopping_cart_outlined,
                      onTap: () {},
                    ),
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

/// Circular white button over the cover photo.
class _OverlayButton extends StatelessWidget {
  const _OverlayButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: AppSize.overlayButton,
        height: AppSize.overlayButton,
        decoration: const BoxDecoration(
          color: AppColors.surface,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: AppIconSize.overlayIcon, color: AppColors.primary),
      ),
    );
  }
}

/// Menu rows grouped under their section headers; with a section
/// chip selected the list holds just that section.
class _MenuList extends StatelessWidget {
  const _MenuList({required this.vm});

  final VendorViewModel vm;

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final sections = vm.data!.sections;
    final visible = vm.selectedSectionId == null
        ? sections
        : sections.where((s) => s.id == vm.selectedSectionId).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final section in visible) ...[
          if (vm.products.any((p) => p.sectionId == section.id)) ...[
            const SizedBox(height: AppSpacing.sm),
            MenuSectionHeader(title: section.name(languageCode)),
            for (final product in vm.products.where(
              (p) => p.sectionId == section.id,
            ))
              MenuItemRow(
                product: product,
                onAdd: () => vm.addToCart(product),
              ),
          ],
        ],
      ],
    );
  }
}
