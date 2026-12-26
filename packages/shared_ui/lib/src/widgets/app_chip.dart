import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Selectable filter chip. The label is already localized (rule 2).
class AppChip extends StatelessWidget {
  const AppChip({
    required this.label,
    this.count,
    this.selected = false,
    this.onSelected,
    this.filled = true,
    this.dense = false,
    this.labelColor,
    super.key,
  });

  final String label;

  /// How many things the chip stands for, when the chip filters a list that
  /// knows its own size (the menu section chips, 26 Dec 2026). Null draws the
  /// label alone, which is what every other chip in the app does. The number is
  /// set apart from the label in the theme's smaller label style, so it reads as
  /// a count and not as part of the word.
  final int? count;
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
        label: _label(context, painted: false),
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
            child: _label(context, painted: true),
          ),
        ),
      ),
    );
  }

  /// The label, with its count beside it when the chip carries one.
  ///
  /// [painted] is the chip that draws its own text: that one keeps the label
  /// style it always had. The filled [ChoiceChip] is left without a style, so
  /// Material's own label style still applies and a chip with no count is
  /// exactly the chip it was before counts existed.
  Widget _label(BuildContext context, {required bool painted}) {
    final count = this.count;
    final textTheme = Theme.of(context).textTheme;
    final labelStyle = painted
        ? textTheme.labelLarge?.copyWith(
            color: labelColor ?? AppColors.textPrimary,
            fontWeight: selected ? AppFontWeights.emphasis : null,
          )
        : null;
    if (count == null) return Text(label, style: labelStyle);
    // one chip, one thing for a screen reader to read: "مشاوي 3", not the word
    // and the number as two separate nodes
    return MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: labelStyle),
          const SizedBox(width: AppSpacing.xs),
          Text(
            AppNumberFormat.integer(
              count,
              Localizations.localeOf(context).languageCode,
            ),
            style: textTheme.labelMedium?.copyWith(
              // A painted chip owns its colours, so the count takes the same
              // one its label does. A filled [ChoiceChip] does not read
              // [labelColor] at all: Material inverts its label when it is
              // selected, and a colour set here would fight that and leave a
              // grey number on a crimson chip. So no colour is set for it, and
              // the count inverts with the label.
              color: painted
                  ? labelColor ?? AppColors.textSecondary
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
