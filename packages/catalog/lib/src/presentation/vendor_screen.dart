import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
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
  const VendorScreen({
    required this.vendorId,
    this.repository,
    this.viewModel,
    this.cartRepository,
    this.onViewCart,
    this.onOpenLink,
    super.key,
  }) : assert(
         (repository != null && cartRepository != null) || viewModel != null,
         'pass repositories, or a view model in tests',
       );

  final String vendorId;

  /// Data source; the caller injects it (perf audit 6: no hidden
  /// defaults).
  final CatalogRepository? repository;

  /// Test hook; null creates the default view model.
  final VendorViewModel? viewModel;

  /// Cart seam (A11); the composition root owns the shared instance.
  final CartRepository? cartRepository;

  /// Cart entry action (cover button and cart bar); the shell routes
  /// guests to sign-in first (Ali 52467270).
  final VoidCallback? onViewCart;

  /// Opens a call or WhatsApp link; null leaves those buttons disabled.
  final void Function(Uri link)? onOpenLink;

  @override
  State<VendorScreen> createState() => _VendorScreenState();
}

class _VendorScreenState extends State<VendorScreen> {
  late final VendorViewModel _vm =
      widget.viewModel ??
      VendorViewModel(
        vendorId: widget.vendorId,
        repository: widget.repository!,
        cartRepository: widget.cartRepository!,
      );

  /// Dispose only a self-created view model, never an injected one.
  late final bool _ownsVm = widget.viewModel == null;

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    if (_ownsVm) _vm.dispose();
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
              child: AppErrorState(message: l10n.loadError, onRetry: _vm.retry),
            );
          }
          if (data == null) {
            return const Center(child: AppLoader());
          }
          // One CustomScrollView with slivers: the header adapts in a
          // SliverToBoxAdapter and the menu rows build lazily in a
          // SliverList (perf audit finding 1; the v1 grid used
          // shrinkWrap + NeverScrollable inside a ListView).
          // AppContentWidth caps the cover and menu column on
          // tablets (Ali 52780749).
          return MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: AppContentWidth(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        _CoverHeader(
                          cart: _vm.cart,
                          onViewCart: widget.onViewCart,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          child: Transform.translate(
                            offset: const Offset(0, -AppSpacing.lg),
                            child: VendorInfoCard(data: data),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          child: VendorContactButtons(
                            phone: data.phone,
                            onOpenLink: widget.onOpenLink,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        MenuSectionChips(
                          sections: data.sections,
                          selectedId: _vm.selectedSectionId,
                          onSelect: _vm.selectSection,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ),
                  ),
                  if (_vm.products.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: AppEmptyState(
                          title: l10n.emptySectionTitle,
                          icon: Icons.restaurant_menu_outlined,
                          actionLabel: l10n.emptySectionAction,
                          onAction: () => _vm.selectSection(null),
                        ),
                      ),
                    )
                  else
                    // grouping comes from the VM (MVVM audit A2); each
                    // section is a header adapter + a lazy SliverList
                    for (final group in _vm.groups) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            0,
                          ),
                          child: MenuSectionHeader(
                            title: group.section.name(
                              Localizations.localeOf(context).languageCode,
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        sliver: SliverList.builder(
                          itemCount: group.products.length,
                          itemBuilder: (context, index) {
                            final product = group.products[index];
                            return MenuItemRow(
                              product: product,
                              onAdd: () => _vm.addToCart(product),
                            );
                          },
                        ),
                      ),
                    ],
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSpacing.md),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      // Narrow listenable: only the bar rebuilds on add-to-cart.
      bottomNavigationBar: ValueListenableBuilder<CartSnapshot>(
        valueListenable: _vm.cart,
        // the floating cart bar caps with the content (Ali 52780749)
        builder: (context, cart, _) => AppContentWidth(
          fillHeight: false,
          child: CartBar(
            itemCount: cart.itemCount,
            totalPiasters: cart.totalPiasters,
            onTap: widget.onViewCart,
          ),
        ),
      ),
    );
  }
}

/// Full-bleed cover with circular white overlay buttons: back on the
/// start side, the cart with its badge on the end side.
class _CoverHeader extends StatelessWidget {
  const _CoverHeader({required this.cart, this.onViewCart});

  /// Cart listenable; only the badge rebuilds on add-to-cart.
  final ValueListenable<CartSnapshot> cart;

  /// Cart entry action; the shell routes guests to sign-in first.
  final VoidCallback? onViewCart;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSize.vendorCover,
      child: Stack(
        children: [
          const Positioned.fill(
            child: AppPhotoPlaceholder(
              radius: 0,
              iconSize: AppIconSize.stateScreen,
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
                  AppIconButton(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.of(context).maybePop(),
                    background: AppColors.surface,
                  ),
                  const Spacer(),
                  ValueListenableBuilder<CartSnapshot>(
                    valueListenable: cart,
                    builder: (context, snapshot, _) => AppCartButton(
                      count: snapshot.itemCount,
                      onTap: onViewCart ?? () {},
                      background: AppColors.surface,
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
