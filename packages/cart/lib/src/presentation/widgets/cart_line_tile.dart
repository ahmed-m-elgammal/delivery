import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../cart_weight_label.dart';

/// One cart row: photo, name, unit price, line total and the quantity
/// stepper (tasks 1.10: quantity edit; stepping down to 0 removes the
/// line).
class CartLineTile extends StatelessWidget {
  const CartLineTile({required this.line, required this.onChanged, super.key});

  final CartLine line;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final lang = Localizations.localeOf(context).languageCode;
    final l10n = CartLocalizations.of(context);
    // the vendor's own photo when the menu has one, the same address and the
    // same empty slot as the menu row it was added from: a line that shows the
    // photo on the menu and a grey shop tile in the cart reads as a bug
    final photoUrl = menuPhotoUrl(line.product.imageKey);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          SizedBox(
            width: AppSize.menuPhoto,
            height: AppSize.menuPhoto,
            child: photoUrl == null
                ? const AppPhotoPlaceholder()
                : AppImage.network(
                    photoUrl,
                    fit: BoxFit.cover,
                    fallback: const AppPhotoPlaceholder(),
                  ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.product.name(lang),
                  style: theme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                // what was chosen, so two lines of one item read differently
                if (line.options.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    [for (final option in line.options) option.name(lang)]
                        .join(' · '),
                    style: theme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                // how much of a weighed item this line is: the amount is the
                // line, so it is said beside the name, not left to the price
                if (line.weightOption != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    cartWeightLabel(l10n, line.weightOption!.grams),
                    style: theme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                // the amount this line was bought at is gone from the shop: the
                // line is kept, and this says why it has no price
                if (weightAmountGoneText(l10n, line) case final gone?) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    gone,
                    style: theme.bodySmall?.copyWith(color: AppColors.primary),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(
                  // the unit price the server gave this configuration; a plain
                  // line's own price is that same number
                  l10n.moneyAmount(
                    AppNumberFormat.egpFromPiasters(
                      line.unitPricePiasters,
                      lang,
                    ),
                    l10n.currencyEgp,
                  ),
                  style: theme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                QuantityStepper(
                  value: line.quantity,
                  valueLabel: AppNumberFormat.integer(line.quantity, lang),
                  // the line's own item: "add" on every row of a cart says
                  // nothing about which row
                  decreaseLabel: l10n.cartLineRemoveOne(line.product.name(lang)),
                  increaseLabel: l10n.cartLineAddAnother(
                    line.product.name(lang),
                  ),
                  min: 0,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
          PriceLabel(
            amount: AppNumberFormat.egpFromPiasters(line.totalPiasters, lang),
            currency: l10n.currencyEgp,
          ),
        ],
      ),
    );
  }
}
