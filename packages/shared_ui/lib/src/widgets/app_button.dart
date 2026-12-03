import 'package:material_ui/material_ui.dart';

enum AppButtonKind { primary, secondary, text }

/// The one button for the whole app. Loading and disabled states built in,
/// minimum 48 px tap target (AGENTS.md rule 3).
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.loading = false,
    super.key,
  });

  /// Already-localized label, never a hardcoded literal (rule 2).
  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = loading ? null : onPressed;
    final child = loading
        ? const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(label);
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
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
      child: button,
    );
  }
}
