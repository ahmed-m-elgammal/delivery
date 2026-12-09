import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Section title (wireframe 1-home: "Open now near you"). The trailing
/// "See all" is gone: Ali dropped it for now (84150019 decision 4), because
/// nothing behind it exists yet.
class SectionHeader extends StatelessWidget {
  const SectionHeader({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: AppFontWeights.emphasis,
            ),
          ),
        ),
      ],
    );
  }
}
