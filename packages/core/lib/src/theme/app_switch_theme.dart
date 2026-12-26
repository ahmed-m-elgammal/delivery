import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// The switch, on its own.
///
/// It lives here rather than in `app_theme.dart` because a switch's colours are
/// a component's, not the app's: a file called app_theme should not be where the
/// answer to "what colour is an off switch" lives, and the next component theme
/// gets the same treatment rather than growing that file.
// A switch says which state it is in, and the off state has to read off.
// Material draws the off thumb in the scheme's outline, and this scheme's
// outline is the brand crimson (controlBorder) because every field border is
// crimson - which made an off switch look on, in the two notifications rows
// that have one (settings, and the rider's own). The off state is stated here in
// neutral colours; the on state is the brand crimson it always was.
//
// Two things a resolver has to say out loud, because Material's defaults are
// built from the scheme and this scheme's outline is a brand colour:
// - the off pill needs an edge that is actually visible: the track is
//   neutralTint (#E7E0DA) on the #FAF6F5 background, 1.22:1, so an outline in
//   the same colour draws no boundary at all. fieldBorder (#8A7F7C) is 3.4:1.
// - a disabled switch is not a live one. Both callers disable the control while
//   the write is in flight, and a resolver that only branches on `selected`
//   paints a disabled switch exactly like a live one, so the control looks
//   tappable, swallows the tap, and the user taps again.
final SwitchThemeData appSwitchTheme = SwitchThemeData(
  thumbColor: WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.disabled)) {
      return AppColors.textSecondary.withValues(alpha: 0.38);
    }
    return states.contains(WidgetState.selected)
        ? AppColors.onPrimary
        : AppColors.textSecondary;
  }),
  trackColor: WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.disabled)) {
      return AppColors.neutralTint.withValues(alpha: 0.5);
    }
    return states.contains(WidgetState.selected)
        ? AppColors.primary
        : AppColors.neutralTint;
  }),
  trackOutlineColor: WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.disabled)) {
      return AppColors.fieldBorder.withValues(alpha: 0.38);
    }
    return states.contains(WidgetState.selected)
        ? Colors.transparent
        : AppColors.fieldBorder;
  }),
);
