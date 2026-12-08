import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Home while the first load runs (tasks 5.21): the header, search bar,
/// hero, category tiles and two vendor cards in the shape they will
/// take, instead of a spinner.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppContentWidth(
      child: AppShimmer(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Row(
              children: [
                const AppSkeleton.circle(size: AppSize.headerLogo),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: 0.45,
                        child: AppSkeleton(),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: 0.7,
                        child: AppSkeleton(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            const AppSkeleton(height: AppSize.tapTarget, radius: AppRadius.md),
            const SizedBox(height: AppSpacing.md),
            const AppSkeleton(height: AppSize.promoCard, radius: AppRadius.md),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.sm),
                  const Expanded(
                    child: AppSkeleton(
                      height: AppSize.categoryIcon * 2,
                      radius: AppRadius.md,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const VendorCardSkeleton(),
            const SizedBox(height: AppSpacing.md),
            const VendorCardSkeleton(),
          ],
        ),
      ),
    );
  }
}

/// One vendor card placeholder: logo block, name, category, prep time
/// and the three pills.
class VendorCardSkeleton extends StatelessWidget {
  const VendorCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppSkeleton(
            width: AppSize.vendorTile,
            height: AppSize.vendorTile,
            radius: AppRadius.md,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 0.6,
                  child: AppSkeleton(),
                ),
                const SizedBox(height: AppSpacing.sm),
                const FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 0.45,
                  child: AppSkeleton(),
                ),
                const SizedBox(height: AppSpacing.sm),
                // the card this stands in for lays its pills out in a Wrap
                // that reflows on a narrow screen (VendorCard), so the
                // placeholder does the same: two 96px chips need 196px, and a
                // 320px phone leaves the column 168px (they overflowed by
                // 28px as a fixed Row)
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: const [
                    AppSkeleton(
                      width: AppSize.vendorLogo,
                      height: AppSize.skeletonChip,
                      radius: AppRadius.sm,
                    ),
                    AppSkeleton(
                      width: AppSize.vendorLogo,
                      height: AppSize.skeletonChip,
                      radius: AppRadius.sm,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
