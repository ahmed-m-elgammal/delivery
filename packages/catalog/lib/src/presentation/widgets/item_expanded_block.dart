import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/cart_repository.dart';
import '../../domain/item_pricing.dart';
import '../../domain/product.dart';
import '../../domain/vendor.dart';
import '../item_view_model.dart';
import '../weight_refusal_text.dart';
import 'item_option_group_card.dart';
import 'item_weight_amounts.dart';

/// The item, opened where its row sits in the vendor's menu list (Ali: no item
/// page, the row itself becomes the item). Its own summary stays at the top, so
/// one more tap folds it back into a plain row, and the items around it stay on
/// screen while the customer picks.
///
/// The number beside the add button is the server's (price_item_line, 0164) for
/// the exact configuration on screen. Nothing here adds an option to a price.
class ItemExpandedBlock extends StatefulWidget {
  const ItemExpandedBlock({
    required this.vendor,
    required this.product,
    required this.cartRepository,
    this.pricing,
    this.photoUrl,
    this.onCollapse,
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

  /// Folds the block back into its row; null leaves the summary inert.
  final VoidCallback? onCollapse;

  /// Test hook; null creates the default view model.
  final ItemViewModel? viewModel;

  @override
  State<ItemExpandedBlock> createState() => _ItemExpandedBlockState();
}

class _ItemExpandedBlockState extends State<ItemExpandedBlock> {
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
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Summary(
                product: product,
                photoUrl: widget.photoUrl,
                languageCode: languageCode,
                available: _vm.price?.available ?? true,
                onTap: widget.onCollapse,
              ),
              if (product.description(languageCode).isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  product.description(languageCode),
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                ),
              ],
              if (_vm.priceFailed) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        // a weighed refusal says what to do about it; only an
                        // unexplained one falls back to the generic sentence
                        weightRefusalText(l10n, _vm.priceErrorCode) ??
                            l10n.itemPriceFailed,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    TextButton(onPressed: _vm.retry, child: Text(l10n.retry)),
                  ],
                ),
              ],
              if (product.soldByWeight) ...[
                const SizedBox(height: AppSpacing.md),
                ItemWeightAmounts(viewModel: _vm),
              ],
              if (_vm.groups.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  l10n.itemOptionsTitle,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final group in _vm.groups) ...[
                  ItemOptionGroupCard(group: group, viewModel: _vm),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.itemQuantity,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  QuantityStepper(
                    value: _vm.quantity,
                    valueLabel: AppNumberFormat.integer(
                      _vm.quantity,
                      languageCode,
                    ),
                    // the item page names its own item, so the two buttons say
                    // what they change
                    decreaseLabel: l10n.itemRemoveOneNamed(
                      _vm.product.name(languageCode),
                    ),
                    increaseLabel: l10n.itemAddAnotherNamed(
                      _vm.product.name(languageCode),
                    ),
                    max: ItemViewModel.maxQuantity,
                    onChanged: _vm.setQuantity,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              _AddRow(viewModel: _vm, languageCode: languageCode),
            ],
          ),
        ),
      ),
    );
  }
}

/// The row, grown: its photo and name, with the way back to a plain row where
/// the row's add button used to sit. The price is said once, beside the add
/// button below, so the open item never shows the same figure twice.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.product,
    required this.photoUrl,
    required this.languageCode,
    required this.available,
    this.onTap,
  });

  final Product product;
  final String? photoUrl;
  final String languageCode;
  final bool available;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final url = photoUrl;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      // tapping the open item closes it again; the role is what says so
      child: Semantics(
        button: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: SizedBox(
                width: AppSize.menuPhoto,
                height: AppSize.menuPhoto,
                child: url == null || url.isEmpty
                    // the app's own empty slot, the same one the row draws, so an
                    // item with no photo still looks finished
                    ? const AppPhotoPlaceholder()
                    : AppImage.network(
                        url,
                        fit: BoxFit.cover,
                        fallback: const AppPhotoPlaceholder(),
                      ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name(languageCode),
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                    ),
                  ),
                  if (!available) ...[
                    const SizedBox(height: AppSpacing.xs),
                    AppStatusPill(
                      label: l10n.itemUnavailable,
                      tone: AppStatusTone.danger,
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.expand_less_rounded,
              color: AppColors.textSecondary,
              size: AppIconSize.meta,
            ),
          ],
        ),
      ),
    );
  }
}

/// What the line costs, and the one action that puts it in the cart.
class _AddRow extends StatelessWidget {
  const _AddRow({required this.viewModel, required this.languageCode});

  final ItemViewModel viewModel;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final total = viewModel.lineTotalPiasters;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // the server's line total for exactly what is selected; a
              // required choice with no answer shows the menu's own price as a
              // floor, said as "from". A weighed item has no floor to state:
              // its figure is the price of a kilo, and "from 45" beside three
              // amounts reads as a discount that is not there.
              if (total == null && viewModel.product.soldByWeight)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    PriceLabel(
                      amount: AppNumberFormat.egpFromPiasters(
                        viewModel.product.pricePerKgPiasters ?? 0,
                        languageCode,
                      ),
                      currency: l10n.currencyEgp,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      l10n.itemPerKilo,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                )
              else if (total == null)
                Text(
                  l10n.itemPriceFrom(
                    AppNumberFormat.egpFromPiasters(
                      viewModel.unitPricePiasters,
                      languageCode,
                    ),
                    l10n.currencyEgp,
                  ),
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                )
              else
                PriceLabel(
                  amount: AppNumberFormat.egpFromPiasters(total, languageCode),
                  currency: l10n.currencyEgp,
                  large: true,
                ),
              if (viewModel.quantity > 1)
                Text(
                  AppNumberFormat.integer(viewModel.quantity, languageCode),
                  style: textTheme.bodySmall?.copyWith(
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
          onPressed: viewModel.canAdd ? viewModel.addToCart : null,
        ),
      ],
    );
  }
}
