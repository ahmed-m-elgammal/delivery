import 'package:material_ui/material_ui.dart';

import 'state_screen_base.dart';

/// Friendly empty screen: icon, title, optional message and action.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    required this.title,
    required this.icon,
    this.message,
    this.actionLabel,
    this.onAction,
    this.primaryAction = false,
    super.key,
  });

  final String title;
  final IconData icon;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Filled primary style for the action when it is the screen's only
  /// way out (reviewer N3 on PR #48); the default text style fits
  /// secondary empty/error-state actions.
  final bool primaryAction;

  @override
  Widget build(BuildContext context) {
    return StateScreenBase(
      title: title,
      icon: icon,
      iconColor: Theme.of(context).colorScheme.outline,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      primaryAction: primaryAction,
    );
  }
}
