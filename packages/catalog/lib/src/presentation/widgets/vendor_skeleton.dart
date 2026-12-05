import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Vendor page while the menu loads (tasks 5.21): cover, info card,
/// contact buttons, section chips and menu rows in their real shape.
class VendorSkeleton extends StatelessWidget {
  const VendorSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppContentWidth(
      child: AppShimmer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const AppSkeleton(height: AppSize.vendorCover, radius: 0),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppSkeleton(
                    height: AppSize.vendorTile,
                    radius: AppRadius.md,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: 0.55,
                    child: AppSkeleton(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      for (var i = 0; i < 2; i++) ...[
                        if (i > 0) const SizedBox(width: AppSpacing.sm),
                        const Expanded(
                          child: AppSkeleton(
                            height: AppSize.tapTarget,
                            radius: AppRadius.md,
                          ),
                        ),
                      ],
                    ],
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
                  const SizedBox(height: AppSpacing.lg),
                  const MenuRowSkeleton(),
                  const MenuRowSkeleton(),
                  const MenuRowSkeleton(),
                  const MenuRowSkeleton(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One menu row placeholder: photo block, name, description line and
/// price.
class MenuRowSkeleton extends StatelessWidget {
  const MenuRowSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppSkeleton(
            width: AppSize.menuPhoto,
            height: AppSize.menuPhoto,
            radius: AppRadius.md,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 0.7,
                  child: AppSkeleton(),
                ),
                const SizedBox(height: AppSpacing.sm),
                const AppSkeletonLines(count: 2, lastWidthFactor: 0.5),
                const SizedBox(height: AppSpacing.sm),
                const FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 0.3,
                  child: AppSkeleton(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
