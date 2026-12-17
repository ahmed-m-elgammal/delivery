import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state_art.dart';
import 'state_screen_base.dart';

/// Friendly empty screen: Lottie accent, title, optional message and
/// action. The accent is decoration; the text carries the meaning.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    required this.title,
    this.art = AppStateArt.empty,
    this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.primaryAction = false,
    super.key,
  });

  final String title;
  final AppStateArt art;
  final String? message;

  /// Optional decorative icon in place of the default empty-state art.
  final IconData? icon;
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
      art: art,
      leading: icon == null
          ? null
          : ExcludeSemantics(
              child: Icon(
                icon,
                size: AppIconSize.stateScreen,
                color: AppColors.textSecondary,
              ),
            ),
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      primaryAction: primaryAction,
    );
  }
}
