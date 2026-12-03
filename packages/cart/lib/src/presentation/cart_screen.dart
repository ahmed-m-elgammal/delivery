import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/cart_localizations.dart';
import 'cart_view_model.dart';
import 'widgets/cart_fee_card.dart';
import 'widgets/cart_line_tile.dart';
import 'widgets/dashed_map_placeholder.dart';
import 'widgets/deliver_to_card.dart';

/// Cart screen: checkout is the cart itself (tasks 5.24), built from
/// wireframe 3-checkout. Single-vendor by default; promo apply and
/// order placement render disabled until their modules land (MVVM
/// audit A14 convention). Guests never reach this screen: every cart
/// entry routes to sign-in first (Ali 52467270).
class CartScreen extends StatefulWidget {
  const CartScreen({
    required this.cartRepository,
    required this.addressLine,
    required this.etaLine,
    this.viewModel,
    this.onAddMoreItems,
    this.onBrowseVendors,
    super.key,
  });

  /// The shared cart seam instance from the composition root
  /// (reviewer condition 4: badge, cart bar and this screen read and
  /// mutate one instance).
  final CartRepository cartRepository;

  /// Already-localized fixture address lines (location module later).
  final String addressLine;
  final String etaLine;

  /// Test hook; null creates the real view model.
  final CartViewModel? viewModel;

  /// "Add more items" returns to where the user came from; null pops.
  final VoidCallback? onAddMoreItems;

  /// Empty-state action; null pops.
  final VoidCallback? onBrowseVendors;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final CartViewModel _viewModel;
  bool _ownsViewModel = false;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        CartViewModel(cartRepository: widget.cartRepository);
  }

  @override
  void dispose() {
    // dispose only self-created view models, never injected ones
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppAppBar(title: l10n.checkoutTitle),
      body: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) {
          if (_viewModel.isEmpty) {
            return AppEmptyState(
              icon: Icons.shopping_cart_outlined,
              title: l10n.emptyCartTitle,
              message: l10n.emptyCartMessage,
              actionLabel: l10n.browseVendors,
              onAction:
                  widget.onBrowseVendors ??
                  () => Navigator.of(context).maybePop(),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              DeliverToCard(
                addressLine: widget.addressLine,
                etaLine: widget.etaLine,
              ),
              const SizedBox(height: AppSpacing.md),
              const DashedMapPlaceholder(),
              const SizedBox(height: AppSpacing.lg),
              for (final part in _viewModel.parts) ...[
                Text(
                  part.vendor.name(lang),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final line in part.lines)
                  CartLineTile(
                    line: line,
                    onChanged: (quantity) => _viewModel.setQuantity(
                      part.vendor.id,
                      line.product.id,
                      quantity,
                    ),
                  ),
              ],
              TextButton(
                onPressed:
                    widget.onAddMoreItems ??
                    () => Navigator.of(context).maybePop(),
                child: Text(l10n.addMoreItems),
              ),
              const SizedBox(height: AppSpacing.sm),
              CartFeeCard(
                itemsSubtotalPiasters: _viewModel.itemsSubtotalPiasters,
                deliveryPiasters: _viewModel.deliveryPiasters,
                totalPiasters: _viewModel.totalPiasters,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      label: l10n.promoCodeHint,
                      enabled: false,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AppButton(
                    label: l10n.applyPromo,
                    kind: AppButtonKind.secondary,
                    onPressed: null, // promo module lands separately
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.cashOnDelivery,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            l10n.payTheRider,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.radio_button_checked,
                      color: AppColors.primary,
                      size: AppIconSize.headerAction,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.freeCancelNote,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: l10n.placeOrder(
                  '${AppNumberFormat.egpFromPiasters(_viewModel.totalPiasters, lang)} ${l10n.currencyEgp}',
                ),
                // order placement lands in its own PR
                onPressed: null,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.cashOnlyNote,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              Text(
                l10n.needHelpWhatsApp,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontWeight: AppFontWeights.emphasis),
              ),
            ],
          );
        },
      ),
    );
  }
}
