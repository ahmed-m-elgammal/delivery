import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/product.dart';

/// Menu section tabs (wireframe 2-vendor: text tabs with an underline
/// on the active one; All first, then the vendor's sections).
class MenuSectionTabs extends StatelessWidget {
  const MenuSectionTabs({
    required this.sections,
    required this.selectedId,
    required this.onSelect,
    super.key,
  });

  final List<MenuSection> sections;

  /// Null means All.
  final String? selectedId;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final tabs = <(String?, String)>[
      (null, l10n.menuAll),
      for (final section in sections)
        (section.id, section.name(languageCode)),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (id, label) in tabs) ...[
            _Tab(
              label: label,
              selected: id == selectedId,
              onTap: () => onSelect(id),
            ),
            if (id != tabs.last.$1) const SizedBox(width: AppSpacing.lg),
          ],
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Text(
            label,
            style: (selected ? textTheme.titleSmall : textTheme.bodyMedium)
                ?.copyWith(
              fontWeight: selected ? AppFontWeights.emphasis : null,
              color: selected ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            height: AppSize.tabIndicator,
            width: AppSize.tabIndicator * AppSize.tabIndicatorAspect,
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : null,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
        ],
      ),
    );
  }
}
