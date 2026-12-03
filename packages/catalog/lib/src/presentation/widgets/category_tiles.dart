import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../domain/category.dart';

/// Vendor-type tiles row (wireframe 1-home: Restaurants, Markets,
/// Supermarkets, Stores as square tiles with icons).
class CategoryTiles extends StatelessWidget {
  const CategoryTiles({required this.categories, super.key});

  final List<Category> categories;

  static IconData _iconFor(String id) => switch (id) {
        'restaurants' => Icons.restaurant_outlined,
        'markets' => Icons.storefront_outlined,
        'supermarkets' => Icons.shopping_cart_outlined,
        'stores' => Icons.store_outlined,
        _ => Icons.category_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    return Row(
      children: [
        for (final category in categories) ...[
          Expanded(
            child: AppCard(
              onTap: () {},
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Column(
                children: [
                  Container(
                    width: AppSize.categoryIcon,
                    height: AppSize.categoryIcon,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Icon(
                      _iconFor(category.id),
                      size: AppIconSize.categoryTile,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      category.name(languageCode),
                      maxLines: 1,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(fontWeight: AppFontWeights.emphasis),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (category != categories.last)
            const SizedBox(width: AppSpacing.sm),
        ],
      ],
    );
  }
}
