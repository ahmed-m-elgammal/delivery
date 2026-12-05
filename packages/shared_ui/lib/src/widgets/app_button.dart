import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_pressable.dart';
import 'app_spinner.dart';

enum AppButtonKind {
  primary,
  secondary,
  text,

  /// White pill with dark text and a leading provider logo (sign-in
  /// with Google and friends). Full-width by convention at call sites.
  provider,
}

/// The one button for the whole app. Loading and disabled states built in,
/// minimum 48 px tap target (AGENTS.md rule 3).
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.loading = false,
    this.leading,
    this.haptic,
    super.key,
  });

  /// Already-localized label, never a hardcoded literal (rule 2).
  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final bool loading;

  /// Optional leading widget (provider logo on provider buttons).
  final Widget? leading;

  /// Haptic played when the finger lifts on the button. Only the actions
  /// that commit something (place order) pass one, so a tap stays quiet
  /// everywhere else.
  final AppHaptic? haptic;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = loading ? null : onPressed;
    Widget child = loading ? const AppSpinner() : Text(label);
    final leading = this.leading;
    if (!loading && leading != null) {
      child = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          leading,
          const SizedBox(width: AppSpacing.sm),
          Flexible(child: child),
        ],
      );
    }
    final button = switch (kind) {
      AppButtonKind.primary => FilledButton(
        onPressed: effectiveOnPressed,
        child: child,
      ),
      AppButtonKind.secondary => OutlinedButton(
        onPressed: effectiveOnPressed,
        child: child,
      ),
      AppButtonKind.text => TextButton(
        onPressed: effectiveOnPressed,
        child: child,
      ),
      AppButtonKind.provider => FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
        ),
        onPressed: effectiveOnPressed,
        child: child,
      ),
    };
    return AppPressable(
      enabled: effectiveOnPressed != null,
      haptic: haptic,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppSize.tapTarget,
          minWidth: AppSize.tapTarget,
        ),
        child: button,
      ),
    );
  }
}
