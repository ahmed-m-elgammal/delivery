import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/category.dart';

/// Horizontal category chips with icons; tapping filters the vendor
/// list, tapping the active chip clears the filter.
class CategoriesRow extends StatelessWidget {
  const CategoriesRow({
    required this.categories,
    required this.selectedId,
    required this.onSelect,
    super.key,
  });

  final List<Category> categories;
  final String? selectedId;
  final void Function(String id) onSelect;

  static const _icons = {
    'vegetables': Icons.eco_outlined,
    'fruits': Icons.apple,
    'bakery': Icons.bakery_dining_outlined,
    'dairy': Icons.egg_alt_outlined,
    'drinks': Icons.emoji_food_beverage_outlined,
    'household': Icons.cleaning_services_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    return SizedBox(
      height: AppSize.categoryChip,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, i) {
          final category = categories[i];
          final selected = category.id == selectedId;
          return _CategoryChip(
            label: category.name(languageCode),
            icon: _icons[category.id] ?? Icons.storefront_outlined,
            selected: selected,
            onTap: () => onSelect(category.id),
          );
        },
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onPrimarySoft : AppColors.textPrimary;
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              Icon(icon, size: AppIconSize.meta, color: fg),
              const SizedBox(width: AppSpacing.xs),
              Text(
                label,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
