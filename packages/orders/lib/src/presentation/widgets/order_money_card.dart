import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/cash_at_the_door.dart';
import '../../domain/order_tracking.dart';

/// What the order costs and how it gets paid, on the tracking screen.
///
/// Three shapes, and which one draws is a money decision, not a layout one:
///
/// - **One bag to pay for at the door** draws the cash card: the breakdown the
///   server priced, the total as the loudest number, the notes the customer
///   might hand over, and one line about refusing an item before paying.
/// - **More than one bag** draws the plain total row. The money at the door is
///   the part's own `cash_to_collect_piasters` (0101), one amount per rider, so
///   an order total said as "have this ready" is a number nobody will ask for.
/// - **A pickup order** draws the branch's own line: the customer pays when
///   they collect, and no rider is coming to the door.
///
/// Anything paid another way - the day the app has another way - keeps the plain
/// total row whatever its flow, because none of the wording above is true of it.
/// The payment check comes first for that reason: it is the same answer for
/// every shape below it.
///
/// Every amount is the server's (`orders.items_total`,
/// `orders.delivery_fee_total`, `orders.discount_total`, `orders.total_payable`).
/// This widget formats what it is handed and never adds anything up, and it
/// names no change: the rider's float is not the app's to promise.
class OrderMoneyCard extends StatelessWidget {
  const OrderMoneyCard({
    required this.detail,
    required this.options,
    required this.selected,
    required this.selectedIndex,
    required this.onSelect,
    super.key,
  });

  final OrderTrackingDetail detail;

  /// The cash options for this order's total, computed by the view model.
  final List<CashPaymentOption> options;

  /// The option the customer picked; null when there are none.
  final CashPaymentOption? selected;

  /// Which of [options] is chosen, so the chip draws as chosen.
  final int selectedIndex;

  /// Picks an option.
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final textTheme = Theme.of(context).textTheme;
    final total = _money(l10n, detail.totalPiasters, languageCode);
    // The payment method is settled once, at the top, for every shape of order:
    // none of the wording below is true of an order paid another way, whichever
    // flow it is on. Everything after this answers only "where" and "how much".
    if (!detail.isCashOnDelivery) return _totalRow(l10n, textTheme, total);
    // a finished order has nothing left to pay at a door or a branch, and the
    // headline above already says how it ended
    if (detail.isOver) return _totalRow(l10n, textTheme, total);
    if (detail.isPickup) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.cashAtBranchTitle,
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
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.cashPayAtBranch,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }
    final chosen = selected;
    // A refusal changes what the order owes, and nothing on the refusal path
    // rewrites `orders.total_payable` (only the discount and promo migrations
    // do). The refused part usually moves to a `refused` step, which ends the
    // order here - but the decision row and the status event are two writes, so
    // the card stops instructing the moment a decision exists rather than one
    // write later.
    if (!detail.oneBagAtTheDoor ||
        detail.refusedParts.isNotEmpty ||
        chosen == null) {
      return _totalRow(l10n, textTheme, total);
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
            selectedIndex: selectedIndex < 0 ? null : selectedIndex,
            onSelected: onSelect,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.cashHaveAmount(
              _money(l10n, chosen.cashPiasters, languageCode),
            ),
            key: const Key('cash_have_line'),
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

  /// The row the screen drew before this card existed: the total and nothing
  /// else. It is what a multi-bag order, a finished order and a read with no
  /// total all get, so the total never disappears from the screen.
  Widget _totalRow(
    OrdersLocalizations l10n,
    TextTheme textTheme,
    String total,
  ) => AppCard(
    child: Row(
      children: [
        Expanded(child: Text(l10n.itemsAndTotal, style: textTheme.titleSmall)),
        Text(total, style: textTheme.titleSmall),
      ],
    ),
  );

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
