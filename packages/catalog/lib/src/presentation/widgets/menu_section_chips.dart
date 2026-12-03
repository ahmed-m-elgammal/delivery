import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/product.dart';

/// Menu section chips (Ali 52413705's reference: rounded chips replace
/// the v1 underline tabs): All plus one chip per section, horizontally
/// scrollable.
class MenuSectionChips extends StatelessWidget {
  const MenuSectionChips({
    required this.sections,
    required this.selectedId,
    required this.onSelect,
    super.key,
  });

  final List<MenuSection> sections;

  /// Null means All.
  final String? selectedId;

  /// Null selects All.
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        children: [
          AppChip(
            label: l10n.filterAll,
            selected: selectedId == null,
            onSelected: (_) => onSelect(null),
          ),
          for (final section in sections) ...[
            const SizedBox(width: AppSpacing.sm),
            AppChip(
              label: section.name(languageCode),
              selected: selectedId == section.id,
              onSelected: (_) => onSelect(section.id),
            ),
          ],
        ],
      ),
    );
  }
}
