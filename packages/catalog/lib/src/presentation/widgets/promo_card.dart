import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/promo.dart';

/// One promo card: badge, title, subtitle. Used in the carousel and as
/// the home hero for a new customer.
class PromoCard extends StatelessWidget {
  const PromoCard({required this.promo, super.key});

  final Promo promo;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    return AppCard(
      color: AppColors.primarySoft,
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
