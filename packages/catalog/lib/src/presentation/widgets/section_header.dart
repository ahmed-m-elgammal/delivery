import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Section title with a trailing "See all" action
/// (wireframe 1-home: "Open now near you").
class SectionHeader extends StatelessWidget {
  const SectionHeader({required this.title, required this.action, super.key});

  final String title;
  final String action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: textTheme.titleMedium
                ?.copyWith(fontWeight: AppFontWeights.emphasis),
          ),
        ),
        Text(
          action,
          style: textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
