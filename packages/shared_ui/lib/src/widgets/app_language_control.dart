import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// One language the control offers: its code and its name written in that
/// language, so a reader who cannot read the current screen can still find it.
class AppLanguageOption {
  const AppLanguageOption({required this.code, required this.label});

  final String code;
  final String label;
}

/// An in-place language choice: a section title with one icon, then one full
/// width row per language. The selected row has a tinted fill, bold text and a
/// tick, so it is never told apart by colour alone. [selectedCode] is the
/// locale the app is running in, not a stored default, so the control and the
/// screen cannot disagree. Used by any screen that offers the choice.
class AppLanguageControl extends StatelessWidget {
  const AppLanguageControl({
    required this.title,
    required this.options,
    required this.selectedCode,
    required this.onSelected,
    super.key,
  });

  final String title;
  final List<AppLanguageOption> options;
  final String selectedCode;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.translate_rounded, color: AppColors.textSecondary),
            const SizedBox(width: AppSpacing.sm),
            Text(
              title,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: AppFontWeights.emphasis,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final option in options)
          _Row(
            option: option,
            selected: option.code == selectedCode,
            onTap: () => onSelected(option.code),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final AppLanguageOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? AppColors.primarySoft : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: const BorderSide(color: AppColors.fieldBorder),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSize.primaryAction,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        option.label,
                        style: textTheme.bodyLarge?.copyWith(
                          fontWeight: selected
                              ? AppFontWeights.emphasis
                              : FontWeight.normal,
                          color: selected
                              ? AppColors.onPrimarySoft
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (selected)
                      const Icon(
                        Icons.check_rounded,
                        color: AppColors.onPrimarySoft,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
