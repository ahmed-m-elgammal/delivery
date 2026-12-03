import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/catalog_localizations.dart';

/// Home promo banner. Copy is fixture marketing text from the ARB
/// until the promo module lands.
class PromoBanner extends StatelessWidget {
  const PromoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.promoTitle,
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.onPrimarySoft,
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
                Text(
                  l10n.promoSubtitle,
                  style: textTheme.bodySmall
                      ?.copyWith(color: AppColors.onPrimarySoft),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.local_offer_outlined,
            size: AppIconSize.stateScreen,
            color: AppColors.primary,
          ),
        ],
      ),
    );
  }
}
