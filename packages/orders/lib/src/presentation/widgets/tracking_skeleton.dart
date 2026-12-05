import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Order tracking while the order loads (tasks 5.21): the big status
/// line, meta, estimate box, and one vendor part card with its step
/// timeline in the shape the real screen takes.
class TrackingSkeleton extends StatelessWidget {
  const TrackingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppContentWidth(
      child: AppShimmer(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            const FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 0.6,
              child: AppSkeleton(height: AppSize.skeletonLine * 2),
            ),
            const SizedBox(height: AppSpacing.sm),
            const FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 0.8,
              child: AppSkeleton(),
            ),
            const SizedBox(height: AppSpacing.md),
            const AppSkeleton(height: AppSize.tapTarget, radius: AppRadius.sm),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: 0.45,
                    child: AppSkeleton(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (var i = 0; i < 4; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Row(
                        children: [
                          const AppSkeleton.circle(size: AppIconSize.step),
                          const SizedBox(width: AppSpacing.md),
                          const Expanded(child: AppSkeleton()),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
