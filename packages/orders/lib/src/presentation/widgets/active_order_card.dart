import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/order.dart';
import '../order_labels.dart';

/// In-flight order card, first thing on the home screen
/// (wireframe 1-home: status summary with a Track action).
class ActiveOrderCard extends StatelessWidget {
  const ActiveOrderCard({
    required this.order,
    this.showIcon = true,
    this.onTrack,
    super.key,
  });

  /// Track action; null renders the button disabled (A14). Wired
  /// since the tracking screen landed (tasks 5.12).
  final VoidCallback? onTrack;

  /// The home variant leads with an icon tile (1-home); the orders
  /// variant does not (6-orders).
  final bool showIcon;

  final ActiveOrderSummary order;

  /// How many bags the order will have arrive. The server's count when the
  /// caller sent one, otherwise every part: a cancelled bag must not be
  /// promised as one that is still coming.
  int _bagsArriving(ActiveOrderSummary order) =>
      order.bagsArriving > 0 ? order.bagsArriving : order.vendorCount;

  /// Third meta element (wireframes 1-home and 6-orders): the total
  /// when the order carries one, otherwise the payment method.
  String _metaThird(OrdersLocalizations l10n, String languageCode) {
    final total = order.totalPiasters;
    if (total == null) return paymentMethodLabel(l10n, order.payment);
    final amount = AppNumberFormat.egpFromPiasters(total, languageCode);
    return l10n.moneyAmount(amount, l10n.currencyEgp);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    return AppCard(
      child: Row(
        children: [
          if (showIcon) ...[
            Container(
              width: AppSize.headerLogo,
              height: AppSize.headerLogo,
              decoration: BoxDecoration(
                color: AppColors.neutralTint,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                size: AppIconSize.meta,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.activeOrderTitle(
                    order.displayId,
                    orderStatusLabel(l10n, order.statusCode),
                  ),
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.activeOrderMeta(
                    vendorCountText(l10n, order.vendorCount, languageCode),
                    itemCountText(l10n, order.itemCount, languageCode),
                    _metaThird(l10n, languageCode),
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                // The customer paid before the rider left. Without this line
                // the only thing on the card about money is the total, and the
                // rider is still coming to a door where nothing is owed.
                if (order.payment == PaymentMethod.prepaid)
                  Text(
                    l10n.activeOrderPaidNote,
                    key: const Key('active_order_prepaid_note'),
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                // The status is the earliest step among the bags still
                // running, so on a multi-vendor order it says nothing about a
                // bag that has already landed. This is the line that does.
                if (order.partsDelivered > 0 &&
                    order.partsDelivered < _bagsArriving(order))
                  Text(
                    l10n.activeOrderBagsArrived(
                      AppNumberFormat.integer(
                        order.partsDelivered,
                        languageCode,
                      ),
                      AppNumberFormat.integer(
                        _bagsArriving(order),
                        languageCode,
                      ),
                    ),
                    key: const Key('active_order_bags_arrived'),
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppButton(label: l10n.track, onPressed: onTrack),
        ],
      ),
    );
  }
}
