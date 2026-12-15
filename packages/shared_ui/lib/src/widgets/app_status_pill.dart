import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

enum AppStatusTone { neutral, inProgress, success, warning, danger }

/// How loud the pill is. [compact] is the list-card size, [large] is for the
/// one state a screen is judged by: bigger text and a filled background, so it
/// reads from across the counter.
enum AppStatusSize { compact, large }

/// Compact order or payment status indicator.
class AppStatusPill extends StatelessWidget {
  const AppStatusPill({
    required this.label,
    this.tone = AppStatusTone.neutral,
    this.size = AppStatusSize.compact,
    super.key,
  });

  final String label;
  final AppStatusTone tone;
  final AppStatusSize size;

  bool get _large => size == AppStatusSize.large;

  Color _background(ColorScheme scheme) => switch (tone) {
    AppStatusTone.neutral => scheme.surfaceContainerHighest,
    AppStatusTone.inProgress => Colors.transparent,
    AppStatusTone.success => AppColors.successSoft,
    // Success and warning read the token pairs directly: the scheme's
    // primaryContainer is the brand tint, and a delivered order must not look
    // like a selected chip or a cancelled one.
    AppStatusTone.warning => AppColors.warningSoft,
    AppStatusTone.danger => scheme.errorContainer,
  };

  Color _foreground(ColorScheme scheme) => switch (tone) {
    AppStatusTone.neutral => scheme.onSurfaceVariant,
    AppStatusTone.inProgress => scheme.primary,
    AppStatusTone.success => AppColors.onSuccessSoft,
    AppStatusTone.warning => AppColors.onWarningSoft,
    AppStatusTone.danger => scheme.onErrorContainer,
  };

  /// The large pill is filled in every tone: a state worth this size is the
  /// one thing on the screen that must not look like a chip.
  Color _filledBackground(ColorScheme scheme) => switch (tone) {
    AppStatusTone.neutral => scheme.surfaceContainerHighest,
    AppStatusTone.inProgress => scheme.primary,
    AppStatusTone.success => AppColors.success,
    AppStatusTone.warning => AppColors.warningSoft,
    AppStatusTone.danger => scheme.errorContainer,
  };

  Color _filledForeground(ColorScheme scheme) => switch (tone) {
    AppStatusTone.neutral => scheme.onSurfaceVariant,
    AppStatusTone.inProgress => scheme.onPrimary,
    AppStatusTone.success => AppColors.onSuccess,
    AppStatusTone.warning => AppColors.onWarningSoft,
    AppStatusTone.danger => scheme.onErrorContainer,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: _large
          ? const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            )
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
      decoration: BoxDecoration(
        color: _large ? _filledBackground(scheme) : _background(scheme),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        // in-progress is outlined and finished states are filled
        // (wireframe 4-tracking); the large pill is filled in every tone
        border: !_large && tone == AppStatusTone.inProgress
            ? Border.all(color: scheme.primary)
            : null,
      ),
      child: Text(
        label,
        style: (_large ? text.labelLarge : text.labelMedium)?.copyWith(
          color: _large ? _filledForeground(scheme) : _foreground(scheme),
          fontWeight: _large ? AppFontWeights.emphasis : null,
        ),
      ),
    );
  }
}
