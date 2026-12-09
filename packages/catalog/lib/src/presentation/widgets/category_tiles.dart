import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/home_category.dart';

/// The browse tiles (Ali 84150019, point 2): two merged tiles, each with its
/// own icon and a one-line subtitle, and a tap that filters the vendor list
/// below on the same screen. A tile is drawn only while its group has a
/// vendor that is open or busy, so a type nobody sells right now never sits
/// on the home as a dead end.
class CategoryTiles extends StatelessWidget {
  const CategoryTiles({
    required this.tiles,
    this.selected,
    this.onTap,
    super.key,
  });

  final List<HomeCategory> tiles;

  /// The tile narrowing the list right now; null shows everything.
  final HomeCategory? selected;

  /// Tile tap; the home view model toggles the filter.
  final ValueChanged<HomeCategory>? onTap;

  static IconData _icon(HomeCategory tile) => switch (tile) {
    HomeCategory.restaurants => Icons.restaurant_rounded,
    HomeCategory.market => Icons.shopping_basket_rounded,
  };

  static String _label(CatalogLocalizations l10n, HomeCategory tile) =>
      switch (tile) {
        HomeCategory.restaurants => l10n.categoryRestaurants,
        HomeCategory.market => l10n.categoryMarket,
      };

  static String _subtitle(CatalogLocalizations l10n, HomeCategory tile) =>
      switch (tile) {
        HomeCategory.restaurants => l10n.categoryRestaurantsSubtitle,
        HomeCategory.market => l10n.categoryMarketSubtitle,
      };

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    final l10n = CatalogLocalizations.of(context);
    return Row(
      children: [
        for (final tile in tiles) ...[
          Expanded(
            child: _CategoryTile(
              icon: _icon(tile),
              label: _label(l10n, tile),
              subtitle: _subtitle(l10n, tile),
              selected: tile == selected,
              onTap: onTap == null ? null : () => onTap!(tile),
            ),
          ),
          if (tile != tiles.last) const SizedBox(width: AppSpacing.sm),
        ],
      ],
    );
  }
}

/// One browse tile: icon square, name and its one-line subtitle. The tile in
/// force takes the soft brand fill and its verified on-colour pair, so the
/// filter a customer is looking at is visible.
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.selected,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final foreground = selected
        ? AppColors.onPrimarySoft
        : AppColors.textPrimary;
    return AppCard(
      onTap: onTap,
      color: selected ? AppColors.primarySoft : null,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          Container(
            width: AppSize.categoryIcon,
            height: AppSize.categoryIcon,
            decoration: BoxDecoration(
              color: selected ? AppColors.surface : AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(
              icon,
              size: AppIconSize.categoryTile,
              color: AppColors.primary,
            ),
          ),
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
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                    color: foreground,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: foreground),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
