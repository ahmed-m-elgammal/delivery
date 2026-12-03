import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The one small inline spinner (AGENTS.md rule 3): buttons, image
/// placeholders and inline loading all use this. Full-screen loading is
/// AppLoader.
class AppSpinner extends StatelessWidget {
  const AppSpinner({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: AppSize.spinner,
      height: AppSize.spinner,
      child: CircularProgressIndicator(strokeWidth: AppSize.spinnerStroke),
    );
  }
}
