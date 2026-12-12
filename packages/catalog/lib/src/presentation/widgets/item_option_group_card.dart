import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../l10n/catalog_localizations.dart';
import '../../domain/item_options.dart';
import '../item_view_model.dart';

/// One set of choices on the item page: its name, what the customer has to do
/// with it, and the choices themselves with the add-on the server resolved for
/// this variant beside each one (flow 1.4).
///
/// A single-answer group draws radios and a multiple-answer group draws
/// checkboxes, because that is the difference a customer reads at a glance
/// without reading the hint.
class ItemOptionGroupCard extends StatelessWidget {
  const ItemOptionGroupCard({
    required this.group,
    required this.viewModel,
    super.key,
  });

  final ItemOptionGroup group;
  final ItemViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final chosen = viewModel.chosenCount(group);
    final waiting = chosen < group.minSelect;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  group.name(languageCode),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppStatusPill(
                label: _hint(l10n),
                tone: waiting ? AppStatusTone.warning : AppStatusTone.neutral,
              ),
            ],
          ),
          if (waiting && group.selectable.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.itemPickOneFirst,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.primary,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          for (final option in group.options)
            _OptionRow(
              group: group,
              option: option,
              selected: viewModel.isChosen(group, option),
              // a full multiple-answer group stops taking picks, and a
              // single-answer group only ever has one, so the rest are
              // dimmed rather than removed: nothing moves under the finger
              // a full multiple-answer group stops taking picks; the rest are
              // dimmed rather than removed, so nothing moves under the finger.
              // A single-answer group is never dimmed: tapping another answer
              // is how a customer changes their mind.
              dimmed: !option.isAvailable ||
                  (group.kind == ItemOptionKind.multiple &&
                      !viewModel.isChosen(group, option) &&
                      group.isFull(chosen)),
              onTap: () => viewModel.toggle(group, option),
              languageCode: languageCode,
            ),
        ],
      ),
    );
  }

  /// What the customer has to do with this group, in four words or fewer. A
  /// group with nothing left to pick says that instead of asking for a choice
  /// the customer cannot make.
  String _hint(CatalogLocalizations l10n) {
    if (group.selectable.isEmpty) return l10n.itemUnavailable;
    if (group.kind == ItemOptionKind.single) {
      return group.isRequired ? l10n.itemChooseOne : l10n.itemOptional;
    }
    if (group.maxSelect == null) {
      return group.isRequired
          ? l10n.itemChooseAtLeast(group.minSelect)
          : l10n.itemOptional;
    }
    return l10n.itemChooseUpTo(group.maxSelect!);
  }
}

/// One choice: its name, the add-on the server priced for it, and whether it is
/// the customer's.
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.group,
    required this.option,
    required this.selected,
    required this.dimmed,
    required this.onTap,
    required this.languageCode,
  });

  final ItemOptionGroup group;
  final ItemOption option;
  final bool selected;
  final bool dimmed;
  final VoidCallback onTap;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final l10n = CatalogLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final multiple = group.kind == ItemOptionKind.multiple;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: dimmed ? null : onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                Icon(
                  !multiple
                      ? (selected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded)
                      : (selected
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded),
                  color: selected
                      ? AppColors.primary
                      : (dimmed ? AppColors.textSecondary : AppColors.primary),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    option.name(languageCode),
                    style: theme.bodyMedium?.copyWith(
                      color: dimmed
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (!option.isAvailable)
                  AppStatusPill(
                    label: l10n.itemSoldOutOption,
                    tone: AppStatusTone.neutral,
                  )
                else if (option.pricePiasters > 0)
                  // the server's add-on for this variant, formatted; the app
                  // never adds it to anything
                  Text(
                    // gen-l10n orders the arguments by placeholder name, so
                    // currency comes before price here
                    l10n.itemOptionPrice(
                      l10n.currencyEgp,
                      AppNumberFormat.egpFromPiasters(
                        option.pricePiasters,
                        languageCode,
                      ),
                    ),
                    style: theme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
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
