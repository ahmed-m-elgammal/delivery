import 'package:material_ui/material_ui.dart';

/// Centered-title app bar; the title is already localized (rule 2).
///
/// The title is optional: a screen whose subject is its own hero (the order
/// number over the restaurant) leaves it out and puts its actions here
/// instead. [leading] and [actions] are the standard AppBar ones, so a back
/// button and the screen's tools sit where a rider expects them.
class AppAppBar extends AppBar {
  AppAppBar({String? title, super.leading, super.actions, super.key})
    : super(title: title == null ? null : Text(title), centerTitle: true);
}
