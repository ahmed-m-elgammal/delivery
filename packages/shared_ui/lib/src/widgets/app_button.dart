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
///
/// A button carries a [label], an [icon], or both. The icon alone is the square
/// form, for the second action beside a filled one (call beside directions);
/// it always comes with a [tooltip], so the picture is never the only thing
/// naming it.
class AppButton extends StatelessWidget {
  const AppButton({
    this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.loading = false,
    this.leading,
    this.icon,
    this.tooltip,
    this.haptic,
    super.key,
  }) : assert(
         label != null || icon != null,
         'a button needs a label or an icon',
       );

  /// Already-localized label, never a hardcoded literal (rule 2). Null draws
  /// the square icon form.
  final String? label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final bool loading;

  /// Optional leading widget (provider logo on provider buttons).
  final Widget? leading;

  /// The button's only content when [label] is null.
  final Widget? icon;

  /// Names the square form for a screen reader and on a long press; ignored
  /// when the button has a label, which names itself.
  final String? tooltip;

  /// Haptic played when the finger lifts on the button. Only the actions
  /// that commit something (place order) pass one, so a tap stays quiet
  /// everywhere else.
  final AppHaptic? haptic;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = loading ? null : onPressed;
    final iconOnly = label == null;
    Widget child;
    if (loading) {
      child = const AppSpinner();
    } else if (iconOnly) {
      child = icon!;
    } else {
      final text = Text(label!);
      final leading = this.leading;
      child = leading == null
          ? text
          : Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                leading,
                const SizedBox(width: AppSpacing.sm),
                Flexible(child: text),
              ],
            );
    }
    const squareStyle = EdgeInsets.zero;
    final button = switch (kind) {
      AppButtonKind.primary => FilledButton(
        style: iconOnly ? FilledButton.styleFrom(padding: squareStyle) : null,
        onPressed: effectiveOnPressed,
        child: child,
      ),
      AppButtonKind.secondary => OutlinedButton(
        style: iconOnly ? OutlinedButton.styleFrom(padding: squareStyle) : null,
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
    final named = iconOnly && tooltip != null
        ? Tooltip(message: tooltip!, child: button)
        : button;
    return AppPressable(
      enabled: effectiveOnPressed != null,
      haptic: haptic,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppSize.tapTarget,
          minWidth: AppSize.tapTarget,
        ),
        child: named,
      ),
    );
  }
}
