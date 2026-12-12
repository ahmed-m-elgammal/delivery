import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../l10n/catalog_localizations.dart';
import '../domain/cart_repository.dart';
import '../domain/item_pricing.dart';
import '../domain/product.dart';
import '../domain/vendor.dart';
import 'item_view_model.dart';
import 'widgets/item_option_group_card.dart';

/// The item page (flow 1.4): the photo, what the dish is, its choices with what
/// each one adds, a quantity, and one button that says what the line costs.
///
/// The number on the button is the server's (price_item_line, 0163), for the
/// exact configuration on screen. The page never adds an option to a price.
class ItemScreen extends StatefulWidget {
  const ItemScreen({
    required this.vendor,
    required this.product,
    required this.cartRepository,
    this.pricing,
    this.photoUrl,
    this.onViewCart,
    this.viewModel,
    super.key,
  });

  final Vendor vendor;
  final Product product;
  final CartRepository cartRepository;

  /// The server's pricing seam; null on a build with no backend.
  final ItemPricing? pricing;

  /// The item's photo, when the vendor has one the app can load.
  final String? photoUrl;

  /// Opens the cart after an add; null leaves the button a plain add.
  final VoidCallback? onViewCart;

  /// Test hook; null creates the default view model.
  final ItemViewModel? viewModel;

  @override
  State<ItemScreen> createState() => _ItemScreenState();
}

class _ItemScreenState extends State<ItemScreen> {
  late final ItemViewModel _vm =
      widget.viewModel ??
      ItemViewModel(
        vendor: widget.vendor,
        product: widget.product,
        cartRepository: widget.cartRepository,
        pricing: widget.pricing,
      );

  late final bool _ownsVm = widget.viewModel == null;

  @override
  void dispose() {
    if (_ownsVm) _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final product = widget.product;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => AppContentWidth(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Photo(url: widget.photoUrl)),
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.md),
                sliver: SliverList.list(
                  children: [
                    Text(
                      product.name(languageCode),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: AppFontWeights.emphasis),
                    ),
                    if (product.description(languageCode).isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        product.description(languageCode),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    _PriceLine(viewModel: _vm, languageCode: languageCode),
                    if (_vm.priceFailed) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.itemPriceFailed,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.primary),
                            ),
                          ),
                          TextButton(
                            onPressed: _vm.retry,
                            child: Text(l10n.retry),
                          ),
                        ],
                      ),
                    ],
                    if (_vm.groups.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        l10n.itemOptionsTitle,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: AppFontWeights.emphasis),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (final group in _vm.groups) ...[
                        ItemOptionGroupCard(group: group, viewModel: _vm),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    _QuantityRow(viewModel: _vm, languageCode: languageCode),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      // its own listener: the bar shows the price, and a rebuild of the body
      // does not reach a Scaffold slot
      bottomNavigationBar: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => _AddBar(
          viewModel: _vm,
          languageCode: languageCode,
          onAdded: widget.onViewCart,
        ),
      ),
    );
  }
}

/// The photo, full bleed under the status bar, with the way back over it.
class _Photo extends StatelessWidget {
  const _Photo({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return Stack(
      children: [
        SizedBox(
          height: AppSize.itemPhoto,
          width: double.infinity,
          child: url == null || url.isEmpty
              // the app's own designed empty slot, the same one the menu rows
              // draw, so a vendor with no photo still looks finished
              ? const AppPhotoPlaceholder(radius: AppRadius.none)
              : AppImage.network(url, fit: BoxFit.cover),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: AppIconButton(
              icon: Icons.arrow_back_rounded,
              onTap: () => Navigator.of(context).maybePop(),
              background: AppColors.surface,
              foreground: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

/// The price the page opens with: the server's figure when it has one, and
/// "from" plus the menu's own price while a required choice is unanswered.
class _PriceLine extends StatelessWidget {
  const _PriceLine({required this.viewModel, required this.languageCode});

  final ItemViewModel viewModel;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final amount = AppNumberFormat.egpFromPiasters(
      viewModel.unitPricePiasters,
      languageCode,
    );
    return Row(
      children: [
        if (viewModel.priceIsExact)
          PriceLabel(amount: amount, currency: l10n.currencyEgp, large: true)
        else
          Text(
            l10n.itemPriceFrom('$amount ${l10n.currencyEgp}'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        const Spacer(),
        if (viewModel.price?.available == false)
          AppStatusPill(
            label: l10n.itemUnavailable,
            tone: AppStatusTone.danger,
          ),
      ],
    );
  }
}

/// How many of this line the customer wants.
class _QuantityRow extends StatelessWidget {
  const _QuantityRow({required this.viewModel, required this.languageCode});

  final ItemViewModel viewModel;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            CatalogLocalizations.of(context).itemQuantity,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        QuantityStepper(
          value: viewModel.quantity,
          valueLabel: AppNumberFormat.integer(viewModel.quantity, languageCode),
          max: ItemViewModel.maxQuantity,
          onChanged: viewModel.setQuantity,
        ),
      ],
    );
  }
}

/// The one action: what the line costs, and Add to cart.
class _AddBar extends StatelessWidget {
  const _AddBar({
    required this.viewModel,
    required this.languageCode,
    this.onAdded,
  });

  final ItemViewModel viewModel;
  final String languageCode;
  final VoidCallback? onAdded;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final total = viewModel.lineTotalPiasters;
    final onAdded = this.onAdded;
    return SafeArea(
      child: AppContentWidth(
        fillHeight: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // the server's line total for exactly what is selected; a
                    // required choice with no answer shows the menu's own price
                    // as a floor, said as "from"
                    if (total == null)
                      Text(
                        l10n.itemPriceFrom(
                          '${AppNumberFormat.egpFromPiasters(viewModel.unitPricePiasters, languageCode)} ${l10n.currencyEgp}',
                        ),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      PriceLabel(
                        amount: AppNumberFormat.egpFromPiasters(
                          total,
                          languageCode,
                        ),
                        currency: l10n.currencyEgp,
                        large: true,
                      ),
                    if (viewModel.quantity > 1)
                      Text(
                        AppNumberFormat.integer(
                          viewModel.quantity,
                          languageCode,
                        ),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              AppButton(
                label: l10n.itemAddToCart,
                loading: viewModel.priceReading && total == null,
                onPressed: viewModel.canAdd
                    ? () {
                        viewModel.addToCart();
                        if (onAdded != null) {
                          onAdded();
                        } else {
                          Navigator.of(context).maybePop();
                        }
                      }
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
