import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// One settings row: optional leading icon, title, optional hint, optional
/// trailing widget. Tapping is optional; a null [onTap] renders a static row.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.title,
    this.leading,
    this.hint,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.hintLtr = false,
    super.key,
  });

  final String title;

  /// The soft tinted circle in front of the title, usually a
  /// [SettingsIconBadge]. Null draws no leading element.
  final Widget? leading;
  final String? hint;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Draws the title in the error color (delete account).
  final bool destructive;

  /// Keeps a phone number reading left to right in Arabic, so the
  /// leading plus does not jump to the end.
  final bool hintLtr;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hint = this.hint;
    final trailing = this.trailing;
    final leading = this.leading;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading,
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.bodyLarge?.copyWith(
                      color: destructive
                          ? AppColors.error
                          : AppColors.textPrimary,
                    ),
                  ),
                  if (hint != null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        hint,
                        textDirection: hintLtr ? TextDirection.ltr : null,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              trailing,
            ],
          ],
        ),
      ),
    );
    final tap = onTap;
    // a row that opens something is a button: it says its name and a reader
    // has to know it can be pressed. The role belongs on this node, not
    // outside it. A row with no tap - the notifications row carries only a
    // switch, and the others go quiet while the screen is busy - is not a
    // button and must not announce as one
    if (tap == null) return row;
    return InkWell(
      onTap: tap,
      child: Semantics(button: true, child: row),
    );
  }
}
