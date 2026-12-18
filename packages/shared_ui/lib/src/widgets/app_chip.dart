import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Selectable filter chip. The label is already localized (rule 2).
class AppChip extends StatelessWidget {
  const AppChip({
    required this.label,
    this.selected = false,
    this.onSelected,
    this.filled = true,
    this.dense = false,
    this.labelColor,
    super.key,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  /// False paints the chip itself instead of a [ChoiceChip]: an unselected
  /// chip gets the surface and hairline border, a selected one paints no
  /// container at all so a fill behind it (the menu section pill) shows
  /// through. Every chip that uses it takes the same padding, so selecting
  /// one never changes the row's widths.
  final bool filled;

  /// Tighter horizontal padding, for a row of chips that has to fit a narrow
  /// phone: three chips at the default padding cost 90 points of a strip that
  /// only has 272 to give.
  final bool dense;

  /// Label color override; null keeps the theme's own.
  final Color? labelColor;

  @override
  Widget build(BuildContext context) {
    if (filled) {
      return ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: onSelected,
        // No checkmark: the chosen chip inverts its fill (brand crimson with
        // white text, 7.5:1 against the white chip beside it), so the state is
        // already a light-or-dark difference that greyscale keeps, and a
        // checkmark would only widen the row.
        showCheckmark: false,
        padding: dense
            ? const EdgeInsets.symmetric(horizontal: AppSpacing.sm)
            : null,
        labelPadding: dense ? EdgeInsets.zero : null,
      );
    }
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      // a painted chip is not a ChoiceChip, so it loses the selected and button
      // semantics Material gave the filled one for free
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onSelected == null ? null : () => onSelected!(!selected),
          customBorder: const StadiumBorder(),
          child: Container(
            // 48 minimum, the same floor the filled chip keeps through
            // Material: the painted chip was 36 and under every target rule
            constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: ShapeDecoration(
              shape: StadiumBorder(
                // same width either way: a selected chip must not be a hair
                // taller than its neighbours
                side: BorderSide(
                  color: selected ? Colors.transparent : AppColors.border,
                ),
              ),
              color: selected ? Colors.transparent : AppColors.surface,
            ),
            child: Text(
              label,
              style: textTheme.labelLarge?.copyWith(
                color: labelColor ?? AppColors.textPrimary,
                fontWeight: selected ? AppFontWeights.emphasis : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
