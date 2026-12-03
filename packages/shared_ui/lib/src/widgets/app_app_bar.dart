import 'package:material_ui/material_ui.dart';

/// Centered-title app bar; the title is already localized (rule 2).
class AppAppBar extends AppBar {
  AppAppBar({required String title, super.actions, super.key})
    : super(title: Text(title), centerTitle: true);
}
