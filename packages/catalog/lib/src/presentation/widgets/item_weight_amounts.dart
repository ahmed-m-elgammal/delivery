import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/weight_option.dart';
import '../item_view_model.dart';

/// The amounts a shop sells a weighed item in (125 g, 500 g, 1 kg), drawn as
/// one answer: a weighed line is one amount, never two (rules-v1 section 10).
///
/// The money for the chosen amount is not worked out here. It arrives from the
/// server when the amount is picked (price_item_line, 0372) and is drawn beside
/// the add button with the rest of the line, so the figure a customer reads is
/// the figure the cart and the order will charge.
class ItemWeightAmounts extends StatelessWidget {
  const ItemWeightAmounts({required this.viewModel, super.key});

  final ItemViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final amounts = viewModel.weightOptions;
    if (amounts.isEmpty) {
      // a weighed item with no amounts cannot be sold; saying so is the point
      // of this whole path, so it is a sentence and not an empty space
      return Text(
        l10n.itemWeightNoAmounts,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: AppColors.primary),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.itemWeightTitle,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: AppFontWeights.emphasis,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final amount in amounts)
          _AmountRow(
            label: weightLabel(l10n, amount.grams),
            selected: viewModel.isWeightChosen(amount),
            onTap: () => viewModel.chooseWeight(amount),
          ),
      ],
    );
  }
}

/// The amount in words, from the one place that decides kilos from grams.
String weightLabel(CatalogLocalizations l10n, int grams) {
  final amount = weightAmountFor(grams);
  final value = AppNumberFormat.integer(amount.value, 'en');
  return amount.isKilograms
      ? l10n.weightKilograms(value)
      : l10n.weightGrams(value);
}

/// One amount: its words and whether it is the customer's.
class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: AppColors.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
