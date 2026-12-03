import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

enum AppStatusTone { neutral, inProgress, success, warning, danger }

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
    AppStatusTone.inProgress => Colors.transparent,
    AppStatusTone.success => scheme.primaryContainer,
    AppStatusTone.warning => scheme.tertiaryContainer,
    AppStatusTone.danger => scheme.errorContainer,
  };

  Color _foreground(ColorScheme scheme) => switch (tone) {
    AppStatusTone.neutral => scheme.onSurfaceVariant,
    AppStatusTone.inProgress => scheme.primary,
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
        // in-progress is outlined, finished states are filled
        // (wireframe 4-tracking)
        border: tone == AppStatusTone.inProgress
            ? Border.all(color: scheme.primary)
            : null,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: _foreground(scheme)),
      ),
    );
  }
}
