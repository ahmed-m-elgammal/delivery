import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// One row inside a section: an icon, a word, and at most one mark at the end.
/// The row is the tap target (56 px, R6), not the card it sits in, so a thumb
/// anywhere on the line lands on the action. A null [onTap] renders the line
/// as plain text: no ink, no ripple, nothing that looks pressable.
class RiderAccountRow extends StatelessWidget {
  const RiderAccountRow({
    required this.label,
    this.icon,
    this.onTap,
    this.trailing,
    this.hint,
    this.destructive = false,
    this.selected = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  /// A tick for the chosen language, a chevron for a row that opens something.
  final Widget? trailing;

  /// A second, smaller line under the label: what the row does, or why it is
  /// off. Null keeps the row a single line.
  final String? hint;

  /// The deletion request: the word in the error colour, never the colour
  /// alone, because the row also carries its own icon and its own verb.
  final bool destructive;

  /// The row is the current choice (the running language). The tint and the
  /// heavier word say so at a glance, where a lone tick at the far end of a
  /// 320-wide row said it from too far away to read as a state.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colour = destructive ? AppColors.error : AppColors.textPrimary;
    final mark = trailing;
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.primaryAction),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: colour),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: text.bodyLarge?.copyWith(
                      color: colour,
                      fontWeight: selected
                          ? AppFontWeights.emphasis
                          : null,
                    ),
                  ),
                  if (hint != null)
                    Text(
                      hint!,
                      style: text.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (mark != null) ...[const SizedBox(width: AppSpacing.sm), mark],
          ],
        ),
      ),
    );
    final tinted = selected
        ? ColoredBox(color: AppColors.surfaceAlt, child: content)
        : content;
    final tap = onTap;
    if (tap == null) return tinted;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(onTap: tap, child: tinted),
    );
  }
}
