import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Centered loading indicator with an optional localized caption.
class AppLoader extends StatelessWidget {
  const AppLoader({this.label, super.key});

  final String? label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          if (label != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(label!),
          ],
        ],
      ),
    );
  }
}
