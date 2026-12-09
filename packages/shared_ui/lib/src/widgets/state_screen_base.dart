import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_button.dart';
import 'app_state_art.dart';

/// Shared layout for empty, error and offline screens: a small Lottie
/// accent, one line of text, an optional second line and an optional
/// action. Not exported; use AppEmptyState/AppErrorState.
///
/// Scrolls instead of overflowing: a 220 px screen at 2x text used to
/// overflow the column (finding on PR #48), so the content now sits in
/// a scroll view that still centers when there is room.
class StateScreenBase extends StatelessWidget {
  const StateScreenBase({
    required this.title,
    this.art = AppStateArt.empty,
    this.leading,
    this.message,
    this.actionLabel,
    this.onAction,
    this.primaryAction = false,
    super.key,
  });

  final String title;
  final AppStateArt art;

  /// Takes the art's slot when given. The loading state has no accent to
  /// show, and a spinner in the same 96 px slot keeps the three states on one
  /// rhythm instead of letting the loading one drift into its own layout.
  final Widget? leading;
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
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.hasBoundedHeight ? constraints.maxHeight : 0,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  leading ?? AppStateArtView(art: art),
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
          ),
        ),
      ),
    );
  }
}
