import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/product.dart';

/// Section header above its menu rows (Ali 52413705's reference: bold
/// name with a crimson accent bar).
class MenuSectionHeader extends StatelessWidget {
  const MenuSectionHeader({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: AppSpacing.xs,
          height: AppSpacing.lg,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: AppFontWeights.emphasis),
        ),
      ],
    );
  }
}

/// One menu item as a full-width row (Ali 52413705's reference,
/// replaces the v1 grid card): photo block with the add button on its
/// bottom corner (or a Sold out badge), name, description line, price.
class MenuItemRow extends StatelessWidget {
  const MenuItemRow({required this.product, required this.onAdd, super.key});

  final Product product;

  /// Add tap; refused by the view model for sold-out products.
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MenuPhoto(product: product, onAdd: onAdd),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name(languageCode),
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  product.description(languageCode),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                PriceLabel(
                  amount: AppNumberFormat.egpFromPiasters(
                    product.pricePiasters,
                    languageCode,
                  ),
                  currency: l10n.currencyEgp,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Menu item photo with the circular add button on its bottom end
/// corner; sold-out items get the badge and no button.
class _MenuPhoto extends StatelessWidget {
  const _MenuPhoto({required this.product, required this.onAdd});

  final Product product;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    return SizedBox(
      width: AppSize.menuPhoto,
      height: AppSize.menuPhoto,
      child: Stack(
        children: [
          const Positioned.fill(child: AppPhotoPlaceholder()),
          if (product.soldOut)
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: AppStatusPill(
                  label: l10n.soldOut,
                  tone: AppStatusTone.neutral,
                ),
              ),
            )
          else
            // AppIconButton keeps a 48px hit area while the visible
            // circle stays AppSize.addButton (MVVM audit A3)
            Align(
              alignment: AlignmentDirectional.bottomStart,
              child: Transform.translate(
                offset: const Offset(0, AppSpacing.xs),
                child: AppIconButton(
                  icon: Icons.add_rounded,
                  onTap: onAdd,
                  haptic: AppHaptic.selection,
                  diameter: AppSize.addButton,
                  iconSize: AppIconSize.meta,
                  background: AppColors.primary,
                  foreground: AppColors.onPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
