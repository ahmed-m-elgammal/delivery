import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_pressable.dart';

/// One choice in a bottom sheet: a tinted icon, its word, and a chevron that
/// points the way the language reads.
///
/// A null [onTap] draws the row dimmed and inert, which is how a choice that
/// exists but cannot be taken today is shown without a button that does
/// nothing.
class AppSheetOption extends StatelessWidget {
  const AppSheetOption({
    required this.icon,
    required this.label,
    this.onTap,
    super.key,
  });

  final IconData icon;

  /// Already-localized label (rule 2).
  final String label;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final on = onTap != null;
    return AppPressable(
      enabled: on,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        // a named choice a reader cannot act on: the row says its word and
        // does nothing when a thumb goes for it
        child: Semantics(
          button: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                Container(
                  width: AppSize.tapTarget,
                  height: AppSize.tapTarget,
                  decoration: BoxDecoration(
                    color: on ? AppColors.primarySoft : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    icon,
                    size: AppIconSize.overlayIcon,
                    color: on ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    label,
                    style: text.titleSmall?.copyWith(
                      color: on ? scheme.onSurface : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (on)
                  Icon(
                    // Direction-aware on its own: chevron_right_rounded carries
                    // matchTextDirection in the pinned Flutter SDK.
                    Icons.chevron_right_rounded,
                    size: AppIconSize.meta,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
