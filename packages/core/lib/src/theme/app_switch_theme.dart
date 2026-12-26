import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// The switch, on its own.
///
/// It lives here rather than in `app_theme.dart` because a switch's colours are
/// a component's, not the app's, and because that file is at the line cap. The
/// colours are unchanged: this is the same block, moved.
// A switch says which state it is in, and the off state has to read off.
// Material draws the off thumb in the scheme's outline, and this scheme's
// outline is the brand crimson (controlBorder) because every field border
// is crimson - which made an off switch look on, on the checkout screen of
// all places. The off state is stated here in neutral colours; the on state
// is the brand crimson it always was.
final SwitchThemeData appSwitchTheme = SwitchThemeData(
  thumbColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.selected)
        ? AppColors.onPrimary
        : AppColors.textSecondary,
  ),
  trackColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.selected)
        ? AppColors.primary
        : AppColors.neutralTint,
  ),
  trackOutlineColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.selected)
        ? Colors.transparent
        : AppColors.neutralTint,
  ),
);
