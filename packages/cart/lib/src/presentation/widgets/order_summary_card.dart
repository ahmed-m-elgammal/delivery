import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/cart_localizations.dart';
import '../quote_failure_text.dart';
import 'clear_cart_button.dart';

/// The order summary card (Ali's reference, 17 Dec): the count in the title, a
/// small info affordance that opens the line items, the item and delivery rows,
/// and the total as the loudest number on the card.
///
/// Every amount is the server's (quote_cart, 0167): this widget formats what it
/// is handed and never adds anything up. While a price is being read, or when
/// the read failed, it shows that state instead of a number.
class OrderSummaryCard extends StatelessWidget {
  const OrderSummaryCard({
    required this.itemCount,
    required this.itemsTotalPiasters,
    required this.deliveryPiasters,
    required this.discountPiasters,
    required this.totalPiasters,
    required this.showDelivery,
    required this.pricing,
    required this.pricingFailed,
    this.failureCode,
    this.onShowLines,
    required this.onRetry,
    this.onClear,
    this.canClear = true,
    super.key,
  });

  /// Units in the order, summed from the server's own lines.
  final int itemCount;

  /// The server's items total; null before a quote answers.
  final int? itemsTotalPiasters;

  /// The server's delivery fee; null before a quote answers.
  final int? deliveryPiasters;

  /// The backend's discount for the applied code, in integer piasters; 0 when
  /// no code applies.
  final int discountPiasters;

  /// The server's total for the cart: quote total minus the code's discount.
  /// Null when there is nothing honest to show.
  final int? totalPiasters;

  /// False on a pickup order, which has no delivery fee (0045).
  final bool showDelivery;

  /// A price read is in flight.
  final bool pricing;

  /// The last price read failed; the card offers a retry.
  final bool pricingFailed;

  /// Why it failed, in the server's own code (`quote_cart:<code>`, 0359), or
  /// null when nothing came back. Nine refusals used to read as one sentence
  /// about the connection; this is what tells them apart.
  final String? failureCode;

  /// Opens the line items. Null on the three-step checkout, whose first step
  /// draws them itself: the info button goes with the sheet it opened.
  final VoidCallback? onShowLines;

  /// Reads the price again after a failure.
  final VoidCallback onRetry;

  /// Empties the cart. Null where the summary is shown without that option.
  final VoidCallback? onClear;

  /// False while place_order is on the wire; see [ClearCartButton.enabled].
  final bool canClear;

  @override
  Widget build(BuildContext context) {
    final l10n = CartLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _Badge(icon: Icons.shopping_bag_outlined),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  l10n.orderSummaryWithCount(itemCount),
                  style: theme.titleMedium?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
              ),
              if (onShowLines != null)
                AppIconButton(
                  icon: Icons.info_outline_rounded,
                  label: l10n.orderSummaryShowItems,
                  diameter: AppSize.iconBadge,
                  iconSize: AppIconSize.rowLeading,
                  foreground: AppColors.primary,
                  onTap: onShowLines!,
                ),
            ],
          ),
          // Clear all sits on its own line under the title. In the title row
          // it took the width the title needed, and on a 390pt phone the title
          // wrapped into "Order Summary (2" and "items)".
          if (onClear != null)
            ClearCartButton(
              itemCount: itemCount,
              onClear: onClear!,
              enabled: canClear,
              compact: true,
            ),
          const Divider(height: AppSpacing.lg),
          if (pricing)
            _PricingLine(text: l10n.pricingWaiting)
          else if (pricingFailed)
            _PricingFailed(
              text: quoteFailureText(l10n, code: failureCode),
              label: l10n.pricingRetry,
              // some refusals are not a connection problem: re-reading prices
              // the same cart for the same missing address and answers the same
              // thing, so no button is offered and the sentence names the way
              // out instead
              onRetry: quoteFailureNeedsNoRetry(failureCode) ? null : onRetry,
            )
          else ...[
            _SummaryRow(
              label: l10n.itemsLabel,
              amount: _money(l10n, itemsTotalPiasters, lang),
            ),
            if (showDelivery)
              _SummaryRow(
                label: l10n.deliveryLabel,
                amount: _money(l10n, deliveryPiasters, lang),
              ),
            if (discountPiasters > 0)
              _SummaryRow(
                label: l10n.discountLabel,
                amount: _money(l10n, discountPiasters, lang),
              ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.totalLabel,
                  style: theme.titleMedium?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                    color: AppColors.onPrimarySoft,
                  ),
                ),
                Text(
                  _money(l10n, totalPiasters, lang),
                  style: theme.titleLarge?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                    color: AppColors.onPrimarySoft,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// An amount as the app writes money, or an em dash while there is none: a
  /// number the server has not agreed to is worse than a visible gap.
  String _money(CartLocalizations l10n, int? piasters, String lang) =>
      piasters == null
      ? _noAmount
      : l10n.moneyAmount(
          AppNumberFormat.egpFromPiasters(piasters, lang),
          l10n.currencyEgp,
        );

  static const String _noAmount = '—';
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.amount});

  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final style = theme.bodyMedium?.copyWith(color: AppColors.textSecondary);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(amount, style: style),
        ],
      ),
    );
  }
}

class _PricingLine extends StatelessWidget {
  const _PricingLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      children: [
        const AppSpinner(),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: theme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _PricingFailed extends StatelessWidget {
  const _PricingFailed({
    required this.text,
    required this.label,
    required this.onRetry,
  });

  final String text;
  final String label;

  /// Null when trying again cannot change the answer.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: theme.bodySmall?.copyWith(color: AppColors.error)),
        if (onRetry != null)
          AppButton(label: label, kind: AppButtonKind.text, onPressed: onRetry),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSize.iconBadge,
      height: AppSize.iconBadge,
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Icon(icon, size: AppIconSize.rowLeading, color: AppColors.primary),
    );
  }
}
