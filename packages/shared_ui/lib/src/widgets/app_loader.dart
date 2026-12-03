import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_spinner.dart';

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
          const AppSpinner(),
          if (label != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(label!),
          ],
        ],
      ),
    );
  }
}
