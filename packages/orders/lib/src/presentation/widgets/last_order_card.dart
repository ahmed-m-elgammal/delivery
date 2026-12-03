import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/orders_localizations.dart';
import '../../domain/order.dart';
import '../order_labels.dart';

/// "Your last order" card, info only. The Order again action lives on
/// the Orders screen instead (Ali 52366683).
class LastOrderCard extends StatelessWidget {
  const LastOrderCard({required this.order, super.key});

  final LastOrderSummary order;

  @override
  Widget build(BuildContext context) {
    final l10n = OrdersLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    return AppCard(
      child: Row(
        children: [
          Container(
            width: AppSize.vendorTile,
            height: AppSize.vendorTile,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(
              Icons.photo_outlined,
              size: AppIconSize.vendorTile,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.lastOrderTitle,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.lastOrderMeta(
                    order.vendorName(languageCode),
                    itemCountText(l10n, order.itemCount, languageCode),
                    AppNumberFormat.egpFromPiasters(
                      order.totalPiasters,
                      languageCode,
                    ),
                    l10n.currencyEgp,
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  l10n.lastOrderDelivered(
                    AppDateFormat.dayMonth(order.deliveredOn, languageCode),
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
