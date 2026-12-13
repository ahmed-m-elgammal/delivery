import 'package:material_ui/material_ui.dart';

/// Centered-title app bar; the title is already localized (rule 2).
///
/// The title is optional: a screen whose subject is its own hero (the order
/// number over the restaurant) leaves it out and puts its actions here
/// instead. [leading] and [actions] are the standard AppBar ones, so a back
/// button and the screen's tools sit where a rider expects them.
class AppAppBar extends AppBar {
  AppAppBar({
    String? title,
    super.leading,
    super.actions,
    this.surfaceTintColor,
    super.key,
  }) : super(
         title: title == null ? null : Text(title),
         centerTitle: true,
         surfaceTintColor: surfaceTintColor,
       );

  /// Null keeps the theme's scrolled-under tint, which is the brand color at
  /// low opacity. Pass [Colors.transparent] on a screen where the brand color
  /// is reserved for one control and must not wash the bar when the list
  /// scrolls under it (the profile redesign).
  final Color? surfaceTintColor;
}
