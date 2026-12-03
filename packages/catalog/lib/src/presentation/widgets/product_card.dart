import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/product.dart';

/// One product in the vendor menu grid (wireframe 2-vendor: photo,
/// name, price, add button; sold out shows the badge and no add).
class ProductCard extends StatelessWidget {
  const ProductCard({required this.product, required this.onAdd, super.key});

  final Product product;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: AppSize.productPhotoAspect,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Stack(
              children: [
                const Center(
                  child: Icon(
                    Icons.photo_outlined,
                    size: AppIconSize.vendorTile,
                    color: AppColors.primary,
                  ),
                ),
                if (product.soldOut)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: AppStatusPill(
                      label: l10n.soldOut,
                      tone: AppStatusTone.neutral,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name(languageCode),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: AppFontWeights.emphasis,
                      color: product.soldOut
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                    ),
                  ),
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
            if (!product.soldOut)
              Container(
                width: AppSize.addButton,
                height: AppSize.addButton,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primary),
                ),
                child: IconButton(
                  onPressed: onAdd,
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.add,
                    size: AppIconSize.meta,
                    color: AppColors.primary,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
