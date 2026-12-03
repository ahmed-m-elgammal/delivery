import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/order.dart';

/// "Your last order" card with the Order again action
/// (wireframe 1-home: one action first, order again).
class LastOrderCard extends StatelessWidget {
  const LastOrderCard({required this.order, super.key});

  final LastOrderSummary order;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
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
                  style: textTheme.titleSmall
                      ?.copyWith(fontWeight: AppFontWeights.emphasis),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.lastOrderMeta(
                    order.vendorName(languageCode),
                    order.itemCount,
                    AppNumberFormat.egpFromPiasters(
                      order.totalPiasters,
                      languageCode,
                    ),
                  ),
                  style: textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                Text(
                  l10n.lastOrderDelivered(order.delivered(languageCode)),
                  style: textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppButton(label: l10n.orderAgain, onPressed: () {}),
        ],
      ),
    );
  }
}
