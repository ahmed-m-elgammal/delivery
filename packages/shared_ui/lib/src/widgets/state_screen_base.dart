import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_button.dart';

/// Shared layout for empty and error screens: icon, title, optional
/// message, optional action. Not exported; use AppEmptyState/AppErrorState.
class StateScreenBase extends StatelessWidget {
  const StateScreenBase({
    required this.title,
    required this.icon,
    required this.iconColor,
    this.message,
    this.actionLabel,
    this.onAction,
    this.primaryAction = false,
    super.key,
  });

  final String title;
  final IconData icon;
  final Color iconColor;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Filled primary style for the action when it is the screen's only
  /// way out (N3 on PR #48); the default text style fits secondary
  /// empty/error-state actions.
  final bool primaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppIconSize.stateScreen, color: iconColor),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                message!,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: actionLabel!,
                kind: primaryAction
                    ? AppButtonKind.primary
                    : AppButtonKind.text,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
