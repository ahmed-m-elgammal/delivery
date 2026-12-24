import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/home_category.dart';

/// Home's open catalogue categories with their approved photos. Labels and
/// swipe direction follow locale, while the same artwork is used in both.
class CategoryTiles extends StatelessWidget {
  const CategoryTiles({
    required this.tiles,
    this.selected,
    this.onTap,
    super.key,
  });

  final List<HomeCategory> tiles;
  final HomeCategory? selected;
  final ValueChanged<HomeCategory>? onTap;

  static String _label(CatalogLocalizations l10n, HomeCategory tile) =>
      switch (tile) {
        HomeCategory.restaurants => l10n.categoryRestaurants,
        HomeCategory.market => l10n.categoryMarket,
        HomeCategory.supermarket => l10n.categorySupermarket,
        HomeCategory.store => l10n.categoryStore,
        HomeCategory.pizza => l10n.categoryPizza,
        HomeCategory.crepes => l10n.categoryCrepes,
        HomeCategory.fattah => l10n.categoryFattah,
        HomeCategory.starters => l10n.categoryStarters,
      };

  static String? _subtitle(CatalogLocalizations l10n, HomeCategory tile) =>
      switch (tile) {
        HomeCategory.restaurants => l10n.categoryRestaurantsSubtitle,
        HomeCategory.market => l10n.categoryMarketSubtitle,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    final l10n = CatalogLocalizations.of(context);
    final tap = onTap;
    final wide = tiles.length <= 2;
    Widget tile(HomeCategory category) => _CategoryTile(
      category: category,
      label: _label(l10n, category),
      subtitle: wide ? _subtitle(l10n, category) : null,
      selected: category == selected,
      wide: wide,
      onTap: tap == null ? null : () => tap(category),
    );
    if (wide) {
      // a lone Supermarket or Store card has no second line, so the cards take
      // the row's height instead of ending short beside a Market card
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final category in tiles) ...[
              if (category != tiles.first) const SizedBox(width: AppSpacing.sm),
              Expanded(child: tile(category)),
            ],
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, bounds) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: bounds.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: tiles.map(tile).toList(),
          ),
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.wide,
    this.onTap,
  });

  final HomeCategory category;
  final String label;
  final String? subtitle;
  final bool selected;
  final bool wide;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final photo = ExcludeSemantics(
      child: AppImage(
        image: AssetImage(
          'assets/categories/${category.name}.png',
          package: 'shared_ui',
        ),
        width: wide ? AppSize.categoryIcon : AppSize.categoryPhoto,
        height: wide ? AppSize.categoryIcon : AppSize.categoryPhoto,
        fit: BoxFit.contain,
        radius: wide ? AppRadius.sm : 0,
      ),
    );
    final theme = Theme.of(context).textTheme;
    if (wide) {
      final detail = subtitle;
      final foreground = selected
          ? AppColors.onPrimarySoft
          : AppColors.textPrimary;
      return AppCard(
        onTap: onTap,
        color: selected ? AppColors.primarySoft : null,
        padding: const EdgeInsets.all(AppSpacing.sm),
        // the card carries the button role inside itself; the selected state
        // has to land on that same node, so it goes inside too
        child: Semantics(
          selected: selected,
          child: Row(
            children: [
              photo,
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.titleSmall?.copyWith(
                        fontWeight: AppFontWeights.emphasis,
                        color: foreground,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodySmall?.copyWith(color: foreground),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      child: AppPressable(
        enabled: onTap != null,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                photo,
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.labelSmall?.copyWith(
                    color: selected ? AppColors.primary : AppColors.textPrimary,
                    decoration: selected ? TextDecoration.underline : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
