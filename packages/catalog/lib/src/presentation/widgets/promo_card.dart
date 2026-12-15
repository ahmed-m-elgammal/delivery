import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/promo.dart';

/// One promo card: badge, title, subtitle. Used in the carousel and as
/// the home hero for a new customer.
class PromoCard extends StatelessWidget {
  const PromoCard({required this.promo, this.onTap, super.key});

  final Promo promo;

  /// Card tap; null when the promo has no action.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    return AppCard(
      color: AppColors.quietSurface,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppStatusPill(
            label: promo.badge(languageCode),
            tone: AppStatusTone.neutral,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            promo.title(languageCode),
            style: textTheme.titleMedium?.copyWith(
              fontWeight: AppFontWeights.emphasis,
            ),
          ),
          Text(
            promo.subtitle(languageCode),
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
