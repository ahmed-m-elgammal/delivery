import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_chip.dart';

/// One scrollable row of localized choices. Directionality controls the start
/// edge and order in RTL, and the row disappears when there are no choices.
class AppChipRow extends StatelessWidget {
  const AppChipRow({
    required this.labels,
    required this.onSelected,
    this.selectedIndex,
    super.key,
  });

  final List<String> labels;
  final ValueChanged<int> onSelected;
  final int? selectedIndex;

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (index, label) in labels.indexed) ...[
            if (index > 0) const SizedBox(width: AppSpacing.sm),
            AppChip(
              label: label,
              selected: index == selectedIndex,
              onSelected: (_) => onSelected(index),
            ),
          ],
        ],
      ),
    );
  }
}
