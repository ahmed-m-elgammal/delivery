import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Orders tab while the first load runs (tasks 5.21): title, filter
/// chips, the in-flight card and past order cards in their real shape.
class OrdersSkeleton extends StatelessWidget {
  const OrdersSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppContentWidth(
      child: AppShimmer(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            const FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 0.4,
              child: AppSkeleton(),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.sm),
                  const AppSkeleton(
                    width: AppSize.vendorLogo,
                    height: AppSize.skeletonChip,
                    radius: AppRadius.sm,
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            const _OrderCardSkeleton(withIcon: true),
            const SizedBox(height: AppSpacing.md),
            const FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 0.3,
              child: AppSkeleton(),
            ),
            const SizedBox(height: AppSpacing.sm),
            const _OrderCardSkeleton(),
            const SizedBox(height: AppSpacing.sm),
            const _OrderCardSkeleton(),
          ],
        ),
      ),
    );
  }
}

/// One order card placeholder; the in-flight variant leads with the
/// icon tile the real card has on the orders tab.
class _OrderCardSkeleton extends StatelessWidget {
  const _OrderCardSkeleton({this.withIcon = false});

  final bool withIcon;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          if (withIcon) ...[
            const AppSkeleton(
              width: AppSize.headerLogo,
              height: AppSize.headerLogo,
              radius: AppRadius.sm,
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          const Expanded(child: AppSkeletonLines(count: 2)),
          const SizedBox(width: AppSpacing.md),
          const AppSkeleton(
            width: AppSize.vendorLogo,
            height: AppSize.skeletonChip,
            radius: AppRadius.sm,
          ),
        ],
      ),
    );
  }
}
