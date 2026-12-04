import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/dish_hit.dart';

/// One search result: dish, vendor, price, and Open or Closed.
class DishHitTile extends StatelessWidget {
  const DishHitTile({required this.hit, required this.onTap, super.key});

  final DishHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hit.name(languageCode), style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  hit.vendorName(languageCode),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                PriceLabel(
                  amount: AppNumberFormat.egpFromPiasters(
                    hit.pricePiasters,
                    languageCode,
                  ),
                  currency: l10n.currencyEgp,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppStatusPill(
            label: hit.isOpen ? l10n.statusOpen : l10n.statusClosed,
            tone: hit.isOpen ? AppStatusTone.success : AppStatusTone.neutral,
          ),
        ],
      ),
    );
  }
}
