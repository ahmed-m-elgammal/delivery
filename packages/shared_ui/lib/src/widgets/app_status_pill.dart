import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

enum AppStatusTone { neutral, success, warning, danger }

/// Compact order or payment status indicator.
class AppStatusPill extends StatelessWidget {
  const AppStatusPill({
    required this.label,
    this.tone = AppStatusTone.neutral,
    super.key,
  });

  final String label;
  final AppStatusTone tone;

  Color _background(ColorScheme scheme) => switch (tone) {
    AppStatusTone.neutral => scheme.surfaceContainerHighest,
    AppStatusTone.success => scheme.primaryContainer,
    AppStatusTone.warning => scheme.tertiaryContainer,
    AppStatusTone.danger => scheme.errorContainer,
  };

  Color _foreground(ColorScheme scheme) => switch (tone) {
    AppStatusTone.neutral => scheme.onSurfaceVariant,
    AppStatusTone.success => scheme.onPrimaryContainer,
    AppStatusTone.warning => scheme.onTertiaryContainer,
    AppStatusTone.danger => scheme.onErrorContainer,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: _background(scheme),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(color: _foreground(scheme)),
      ),
    );
  }
}
