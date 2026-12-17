import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/dish_hit_group.dart';

/// One vendor's results: the name once, and Open or Closed once.
///
/// The state is the vendor's own (is_open), not a property of each dish, so it
/// is read here above the dishes instead of on every card. A closed vendor's
/// header is the one place the list says so.
class SearchVendorHeader extends StatelessWidget {
  const SearchVendorHeader({required this.group, super.key});

  final DishHitGroup group;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.sm,
        bottom: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              group.vendorName(languageCode),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: AppFontWeights.emphasis,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppStatusPill(
            label: group.isOpen ? l10n.statusOpen : l10n.statusClosed,
            tone: group.isOpen ? AppStatusTone.success : AppStatusTone.neutral,
          ),
        ],
      ),
    );
  }
}
