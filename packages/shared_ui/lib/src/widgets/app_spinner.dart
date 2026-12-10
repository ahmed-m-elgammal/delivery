import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The one small inline spinner (AGENTS.md rule 3): buttons, image
/// placeholders and inline loading all use this. Full-screen loading is
/// AppLoader.
class AppSpinner extends StatelessWidget {
  const AppSpinner({this.color, super.key});

  /// The arc's colour; null keeps the theme's primary. A spinner inside a
  /// filled control passes the colour it is read on.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppSize.spinner,
      height: AppSize.spinner,
      child: CircularProgressIndicator(
        strokeWidth: AppSize.spinnerStroke,
        color: color,
      ),
    );
  }
}
