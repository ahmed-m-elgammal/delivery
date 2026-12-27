import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The estimated-time row on the tracking screen (Q-J: preparation plus travel).
///
/// Its own widget so the screen stays under the line cap, and because the row
/// is a label and a value with no decisions in it.
class EstimateRow extends StatelessWidget {
  const EstimateRow({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: textTheme.bodyMedium)),
          Text(
            value,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
