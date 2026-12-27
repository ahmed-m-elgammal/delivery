import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import '../domain/cart_repository.dart';
import '../domain/catalog_repository.dart';
import '../domain/item_pricing.dart';
import '../domain/menu_photo.dart';
import '../domain/product.dart';
import '../domain/vendor_page_data.dart';
import 'vendor_view_model.dart';
import 'widgets/cart_bar.dart';
import 'widgets/item_expanded_block.dart';
import 'widgets/menu_item_row.dart';
import 'widgets/menu_row_with_quantity.dart';
import 'widgets/pharmacy_notice.dart';
import 'widgets/vendor_chips_header.dart';
import 'widgets/vendor_cover_header.dart';
import 'widgets/vendor_skeleton.dart';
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
    this.onCall,
    this.onWhatsApp,
    this.pricing,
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

  /// Call action with the branch's number; the composition root opens the
  /// dialer. Null leaves the button out (no platform call in this package).
  final ValueChanged<String>? onCall;

  /// WhatsApp action with the branch's number; the composition root opens
  /// `wa.me`. Null leaves the button out.
  final ValueChanged<String>? onWhatsApp;

  /// The server's pricing seam, threaded to the opened item so the price a
  /// customer reads there is the server's (flow 1.4).
  final ItemPricing? pricing;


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

  /// The one product opened in place in the menu list (Ali: no item page). Null
  /// leaves every row closed.
  String? _openProductId;

  /// Opens a row into its item, closing whichever one was open: one item at a
  /// time keeps the list around it readable.
  void _open(Product product) => setState(() => _openProductId = product.id);

  /// Folds the open item back into its plain row.
  void _close() => setState(() => _openProductId = null);

  final ScrollController _scroll = ScrollController();

  /// Cover zoom, fed by the scroll offset through its own notifier so a
  /// scroll frame repaints the cover alone, not the whole page.
  final ValueNotifier<double> _coverScale = ValueNotifier<double>(1);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _vm.load();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _coverScale.dispose();
    if (_ownsVm) _vm.dispose();
    super.dispose();
  }

  /// The cover grows by [AppMotion.coverZoom] as the first screen of
  /// scrolling goes by, then holds.
  void _onScroll() {
    final progress = (_scroll.offset / AppSize.vendorCover).clamp(0.0, 1.0);
    _coverScale.value = 1 + progress * AppMotion.coverZoom;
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
                message: _vm.offline ? l10n.offlineError : l10n.loadError,
                art: _vm.offline ? AppStateArt.offline : AppStateArt.error,
                detail: _vm.errorDetail,
                retryLabel: l10n.retry,
                onRetry: _vm.retry,
              ),
            );
          }
          return AppSkeletonGate(
            loading: data == null,
            skeleton: const VendorSkeleton(),
            builder: (context) => _loaded(context, l10n, data!),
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

  Widget _loaded(
    BuildContext context,
    CatalogLocalizations l10n,
    VendorPageData data,
  ) {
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
        child: RefreshIndicator(
          onRefresh: _vm.refresh,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    ValueListenableBuilder<double>(
                      valueListenable: _coverScale,
                      builder: (context, scale, _) => VendorCoverHeader(
                        cart: _vm.cart,
                        scale: scale,
                        onViewCart: widget.onViewCart,
                        coverKey: data.vendor.coverKey,
                        typeCode: data.vendor.typeCode,
                      ),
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
                      // A branch with no number, or only a number this app
                      // cannot dial, gets one plain line where the buttons
                      // were, never a button that does nothing (gap list 5.1).
                      child: data.dialablePhones.isEmpty
                          ? AppBidiText(
                              l10n.vendorNoContact,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.textSecondary),
                            )
                          : VendorContactButtons(
                              numbers: data.dialablePhones,
                              labelWithNumber: data.phones.length > 1,
                              onCall: widget.onCall,
                              onWhatsApp: widget.onWhatsApp,
                            ),
                    ),
                    // a pharmacy says what it sells before the menu starts
                    // (0341): the customer-facing half of the listing rule
                    if (data.vendor.isPharmacy) ...[
                      const SizedBox(height: AppSpacing.sm),
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: PharmacyNotice(),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: VendorChipsHeader(
                  sections: _vm.sections,
                  selectedId: _vm.selectedSectionId,
                  onSelect: _vm.selectSection,
                  counts: _vm.sectionCounts,
                  // a menu with nothing to draw says nothing rather than
                  // "All 0", which reads like an invitation to an empty page
                  allCount: _vm.productCount == 0 ? null : _vm.productCount,
                ),
              ),
              // guard on what is drawn, not on what was read: a menu whose
              // every row is uncategorised has products and no groups, and
              // guarding on products left it with a bare page and no message
              if (!_vm.hasRows)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    // the way back to All is only a way back when a section
                    // was chosen; on an empty menu the button would point at
                    // the chip already selected
                    child: AppEmptyState(
                      // with no section chosen this is not a section that is
                      // empty, it is a shop with no dishes yet
                      title: _vm.selectedSectionId == null
                          ? l10n.emptyMenuTitle
                          : l10n.emptySectionTitle,
                      actionLabel: _vm.selectedSectionId == null
                          ? null
                          : l10n.emptySectionAction,
                      onAction: _vm.selectedSectionId == null
                          ? null
                          : () => _vm.selectSection(null),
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
                        if (product.id == _openProductId) {
                          return ItemExpandedBlock(
                            key: ValueKey('item-${product.id}'),
                            vendor: data.vendor,
                            product: product,
                            cartRepository: _vm.cartRepository,
                            pricing: widget.pricing,
                            photoUrl: menuPhotoUrl(product.imageKey),
                            onCollapse: _close,
                          );
                        }
                        return MenuRowWithQuantity(
                          product: product,
                          parts: _vm.parts,
                          quantityOf: _vm.quantityOf,
                          onAdd: _vm.addToCart,
                          onQuantity: _vm.setQuantity,
                          onOpen: _open,
                        );
                      },
                    ),
                  ),
                ],
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
            ],
          ),
        ),
      ),
    );
  }
}
