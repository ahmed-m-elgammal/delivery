import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/cash_at_the_door.dart';
import '../../domain/order_tracking.dart';

/// What the order costs and how it gets paid, on the tracking screen.
///
/// Cash at the door is the only method v1 takes (AGENTS.md rule 6), so an order
/// still being paid draws the cash card: the breakdown the server priced, the
/// total as the loudest number, the cash to have ready and the change back. An
/// order that is over, or a read with no total, draws the plain total row
/// instead - the total never disappears from the screen.
///
/// Every amount here is the server's (`orders.items_total`,
/// `orders.delivery_fee_total`, `orders.discount_total`,
/// `orders.total_payable`). This widget formats what it is handed and never
/// adds anything up; the one subtraction is the change, from the total the
/// screen already shows.
class OrderMoneyCard extends StatelessWidget {
  const OrderMoneyCard({
    required this.detail,
    required this.options,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final OrderTrackingDetail detail;

  /// The cash options for this order's total, computed by the view model.
  final List<CashPaymentOption> options;

  /// The option the customer picked; null when there are none.
  final CashPaymentOption? selected;

  /// Picks an option.
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final textTheme = Theme.of(context).textTheme;
    final total = _money(l10n, detail.totalPiasters, languageCode);
    final chosen = selected;
    if (!detail.isCashOnDelivery || detail.isOver || chosen == null) {
      return AppCard(
        child: Row(
          children: [
            Expanded(
              child: Text(l10n.itemsAndTotal, style: textTheme.titleSmall),
            ),
            Text(total, style: textTheme.titleSmall),
          ],
        ),
      );
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.cashAtTheDoorTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
              ),
              Text(
                total,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: AppFontWeights.emphasis,
                ),
              ),
            ],
          ),
          const Divider(height: AppSpacing.lg),
          if (detail.hasMoneyBreakdown) ...[
            _MoneyRow(
              label: l10n.cashItemsLabel,
              amount: _money(l10n, detail.itemsTotalPiasters, languageCode),
            ),
            if (detail.deliveryFeePiasters > 0)
              _MoneyRow(
                label: l10n.cashDeliveryLabel,
                amount: _money(l10n, detail.deliveryFeePiasters, languageCode),
              ),
            if (detail.discountPiasters > 0)
              _MoneyRow(
                label: l10n.cashDiscountLabel,
                amount: _money(l10n, detail.discountPiasters, languageCode),
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Text(
            l10n.cashPayingWith,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppChipRow(
            labels: [
              for (final option in options)
                option.isExact
                    ? l10n.cashExact
                    : AppNumberFormat.egpFromPiasters(
                        option.cashPiasters,
                        languageCode,
                      ),
            ],
            selectedIndex: options.indexOf(chosen),
            onSelected: onSelect,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            chosen.isExact
                ? l10n.cashHaveExact(total)
                : l10n.cashHaveReady(
                    _money(l10n, chosen.cashPiasters, languageCode),
                    _money(l10n, chosen.changePiasters, languageCode),
                  ),
            key: const Key('cash_change_line'),
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.cashCheckBag,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// An amount as the app writes money: the number through the shared
  /// formatter, the currency from the order's own words.
  String _money(OrdersLocalizations l10n, int piasters, String languageCode) =>
      l10n.moneyAmount(
        AppNumberFormat.egpFromPiasters(piasters, languageCode),
        l10n.currencyEgp,
      );
}

class _MoneyRow extends StatelessWidget {
  const _MoneyRow({required this.label, required this.amount});

  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [Text(label, style: style), Text(amount, style: style)],
      ),
    );
  }
}
