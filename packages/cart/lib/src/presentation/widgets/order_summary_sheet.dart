import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/checkout_line_view.dart';
import '../cart_view_model.dart';
import '../../../l10n/cart_localizations.dart';

/// The line items behind the summary's info affordance: what is in the order,
/// how many of each, what the server charged for the line, and the stepper that
/// changes it. The summary itself keeps the order-level numbers.
Future<void> showOrderSummarySheet(
  BuildContext context, {
  required List<CheckoutLineView> lines,
  required int? totalPiasters,
  required void Function(String vendorId, String lineKey, int quantity)
  onQuantity,
  required VoidCallback onAddMore,
}) => AppBottomSheet.show<void>(
  context,
  isScrollControlled: true,
  child: OrderSummarySheet(
    lines: lines,
    totalPiasters: totalPiasters,
    onQuantity: onQuantity,
    onAddMore: onAddMore,
  ),
);

class OrderSummarySheet extends StatelessWidget {
  const OrderSummarySheet({
    required this.lines,
    required this.totalPiasters,
    required this.onQuantity,
    required this.onAddMore,
    super.key,
  });

  final List<CheckoutLineView> lines;

  /// The order total the summary shows; null while there is no quote.
  final int? totalPiasters;

  final void Function(String vendorId, String lineKey, int quantity) onQuantity;

  /// Back to the menu to add more.
  final VoidCallback onAddMore;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.orderSummaryDetails,
          style: theme.titleMedium?.copyWith(
            fontWeight: AppFontWeights.emphasis,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in lines)
                  _LineRow(line: line, onQuantity: onQuantity),
                const Divider(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(l10n.totalLabel, style: theme.titleMedium),
                    Text(
                      totalPiasters == null
                          ? _noAmount
                          : l10n.moneyAmount(
                              AppNumberFormat.egpFromPiasters(
                                totalPiasters!,
                                lang,
                              ),
                              l10n.currencyEgp,
                            ),
                      style: theme.titleMedium?.copyWith(
                        fontWeight: AppFontWeights.emphasis,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: l10n.addMoreItems,
          kind: AppButtonKind.text,
          onPressed: () {
            Navigator.of(context).maybePop();
            onAddMore();
          },
        ),
      ],
    );
  }

  static const String _noAmount = '—';
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.onQuantity});

  final CheckoutLineView line;
  final void Function(String vendorId, String lineKey, int quantity) onQuantity;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context).textTheme;
    final variant = line.variantLabel;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.name, style: theme.titleSmall),
                if (variant != null && variant.isNotEmpty)
                  Text(
                    variant,
                    style: theme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                if (line.options.isNotEmpty)
                  Text(
                    line.options.join(' · '),
                    style: theme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                QuantityStepper(
                  value: line.quantity,
                  valueLabel: AppNumberFormat.integer(line.quantity, lang),
                  min: 0,
                  onChanged: (quantity) =>
                      onQuantity(line.vendorId, line.lineKey, quantity),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            line.lineTotalPiasters == null
                ? _noAmount
                : l10n.moneyAmount(
                    AppNumberFormat.egpFromPiasters(
                      line.lineTotalPiasters!,
                      lang,
                    ),
                    l10n.currencyEgp,
                  ),
            style: theme.titleSmall,
          ),
        ],
      ),
    );
  }

  static const String _noAmount = '—';
}

/// Opens the line items for the cart as it stands, with the stepper that
/// changes a quantity and the way back to the menu.
Future<void> openOrderSummary(
  BuildContext context, {
  required CartViewModel viewModel,
  required VoidCallback onAddMore,
}) {
  final lang = Localizations.localeOf(context).languageCode;
  return showOrderSummarySheet(
    context,
    lines: viewModel.summary.linesFor(lang),
    totalPiasters: viewModel.summary.totalPiasters,
    onQuantity: viewModel.setQuantity,
    onAddMore: onAddMore,
  );
}
