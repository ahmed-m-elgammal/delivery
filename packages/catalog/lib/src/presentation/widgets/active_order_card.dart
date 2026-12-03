import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/order.dart';

/// In-flight order card, first thing on the home screen
/// (wireframe 1-home: status summary with a Track action).
class ActiveOrderCard extends StatelessWidget {
  const ActiveOrderCard({required this.order, super.key});

  final ActiveOrderSummary order;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    return AppCard(
      child: Row(
        children: [
          Container(
            width: AppSize.headerLogo,
            height: AppSize.headerLogo,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              size: AppIconSize.meta,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.activeOrderTitle(
                    order.displayId,
                    order.status(languageCode),
                  ),
                  style: textTheme.titleSmall
                      ?.copyWith(fontWeight: AppFontWeights.emphasis),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.activeOrderMeta(
                    order.vendorCount,
                    order.itemCount,
                    order.payment(languageCode),
                  ),
                  style: textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppButton(label: l10n.track, onPressed: () {}),
        ],
      ),
    );
  }
}
