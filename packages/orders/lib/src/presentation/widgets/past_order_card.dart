import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/order.dart';
import '../order_labels.dart';

/// One past order (wireframe 6-orders: vendor name, Delivered pill,
/// date · items · total, the cancel reason when there is one, optional note,
/// Order again action - the action Ali 52366683 moved here from home).
class PastOrderCard extends StatelessWidget {
  const PastOrderCard({required this.order, this.onOrderAgain, super.key});

  final PastOrderSummary order;

  /// Puts the order's lines back in the cart. Without it, or for an old
  /// order with no recorded variants, the button stays disabled.
  final void Function(PastOrderSummary order)? onOrderAgain;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final note = order.note(languageCode);
    final cancelReason = order.cancelReason;
    // The title names the first vendor, so an order from more than one kitchen
    // says how many it came from. One vendor reads as it always did.
    final dateText = AppDateFormat.dayMonth(order.date, languageCode);
    final itemsText = itemCountText(l10n, order.itemCount, languageCode);
    final totalText = AppNumberFormat.egpFromPiasters(
      order.totalPiasters,
      languageCode,
    );
    final meta = order.vendorCount > 1
        ? l10n.pastOrderMetaWithVendors(
            dateText,
            vendorCountText(l10n, order.vendorCount, languageCode),
            itemsText,
            totalText,
            l10n.currencyEgp,
          )
        : l10n.pastOrderMeta(dateText, itemsText, totalText, l10n.currencyEgp);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.vendorName(languageCode),
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
              ),
              AppStatusPill(
                label: orderStatusLabel(l10n, order.statusCode),
                tone: AppStatusTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            meta,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          if (cancelReason != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              cancelReason,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (note != null) ...[
            const SizedBox(height: AppSpacing.xs),
            AppBidiText(
              note,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          // Ali 61983027: the action and the reason it cannot be used sit
          // in the same place. A greyed button with nothing beside it reads
          // as a broken feature, not as a rule, and a phone has no tooltip.
          // With no handler the action can never work, so it is not drawn.
          if (onOrderAgain != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  AppButton(
                    label: l10n.orderAgain,
                    onPressed: order.lines.isEmpty
                        ? null
                        : () => onOrderAgain!(order),
                  ),
                  if (order.lines.isEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      l10n.orderAgainUnavailable,
                      textAlign: TextAlign.end,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
