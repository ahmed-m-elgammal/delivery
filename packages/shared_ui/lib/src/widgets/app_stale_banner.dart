import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// A banner pinned above a list whose last refresh failed: the rows on screen
/// are real but may be out of date.
///
/// Icon plus words, so the state is not carried by colour alone, and the icon
/// is the part a rider reads first. One widget for every screen that shows
/// stale data, so the words and the look cannot drift apart.
class AppStaleBanner extends StatelessWidget {
  const AppStaleBanner({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.errorSoft,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: AppIconSize.headerAction,
              color: AppColors.error,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
