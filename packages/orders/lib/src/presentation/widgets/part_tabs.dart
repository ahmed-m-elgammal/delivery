import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Underlined vendor tabs (wireframe 4-tracking). Scrolls sideways so
/// three vendors (max_vendors_per_cart) never overflow at any width.
class PartTabs extends StatelessWidget {
  const PartTabs({
    required this.labels,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            InkWell(
              onTap: () => onSelected(i),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: AppSpacing.xs / 2,
                      color: i == selected
                          ? AppColors.controlBorder
                          : AppColors.border,
                    ),
                  ),
                ),
                child: Text(
                  labels[i],
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: i == selected
                        ? AppFontWeights.emphasis
                        : FontWeight.normal,
                    color: i == selected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
