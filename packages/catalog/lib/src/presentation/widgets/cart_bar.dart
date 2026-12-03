import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';

/// Bottom cart bar on the vendor page (wireframe 2-vendor: item count
/// and total on the left, View cart on the right).
class CartBar extends StatelessWidget {
  const CartBar({
    required this.itemCount,
    required this.totalPiasters,
    this.onTap,
    super.key,
  });

  final int itemCount;
  final int totalPiasters;

  /// View-cart action; the shell routes guests to sign-in first
  /// (Ali 52467270). Null until the cart screen lands.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: AppCard(
          color: AppColors.primary,
          onTap: onTap ?? () {},
          child: Row(
            children: [
              Text(
                l10n.cartBarLabel(
                  AppNumberFormat.integer(itemCount, languageCode),
                  AppNumberFormat.egpFromPiasters(
                    totalPiasters,
                    languageCode,
                  ),
                  l10n.currencyEgp,
                ),
                style: textTheme.titleSmall?.copyWith(
                  color: AppColors.onPrimary,
                  fontWeight: AppFontWeights.emphasis,
                ),
              ),
              const Spacer(),
              Text(
                l10n.viewCart,
                style: textTheme.titleSmall?.copyWith(
                  color: AppColors.onPrimary,
                  fontWeight: AppFontWeights.emphasis,
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: AppColors.onPrimary,
                size: AppIconSize.meta,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
