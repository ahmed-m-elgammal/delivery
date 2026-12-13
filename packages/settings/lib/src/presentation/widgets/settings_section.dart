import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// A titled card of rows, separated by hairlines (profile wireframe).
///
/// The card is a tonal fill, not an outline: no border and no shadow, so a
/// group reads as one surface on the neutral page (Ali 123035249: drop the
/// black borders, use tonal filled cards).
class SettingsSection extends StatelessWidget {
  const SettingsSection({required this.rows, this.title, super.key});

  /// Section header above the card. Null draws the card alone, which is what
  /// the delete-account group at the bottom of the screen uses.
  final String? title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final title = this.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.sm,
              bottom: AppSpacing.sm,
            ),
            child: Text(
              title,
              style: textTheme.labelLarge?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        AppCard(
          padding: EdgeInsets.zero,
          color: AppColors.surface,
          elevation: AppElevation.flat,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: AppSize.hairline),
                rows[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}
