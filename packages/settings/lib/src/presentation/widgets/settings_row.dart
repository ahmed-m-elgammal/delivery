import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// One settings row: title, optional hint, optional trailing widget.
/// Tapping is optional; a null [onTap] renders a static row.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.title,
    this.hint,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.hintLtr = false,
    super.key,
  });

  final String title;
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
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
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
      ),
    );
  }
}
