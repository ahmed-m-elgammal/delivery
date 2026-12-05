import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// One placeholder block in the shape real content will take while a
/// screen loads (tasks 5.21). Blocks paint the token fill; wrap a group
/// of them in an [AppShimmer] for the sweep.
class AppSkeleton extends StatelessWidget {
  const AppSkeleton({
    this.width,
    this.height = AppSize.skeletonLine,
    this.radius = AppRadius.sm,
    super.key,
  });

  /// Round variant for logos, avatars and step markers.
  const AppSkeleton.circle({required double size, super.key})
    : width = size,
      height = size,
      radius = size;

  /// Null fills the width its parent gives it.
  final double? width;

  /// Null fills the height its parent gives it (an image slot).
  final double? height;

  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// A stack of placeholder text lines; the last one is shorter, the way
/// a real paragraph ends.
class AppSkeletonLines extends StatelessWidget {
  const AppSkeletonLines({
    this.count = 3,
    this.lastWidthFactor = 0.6,
    super.key,
  });

  final int count;
  final double lastWidthFactor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpacing.sm),
            child: FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: i == count - 1 ? lastWidthFactor : 1,
              child: const AppSkeleton(),
            ),
          ),
      ],
    );
  }
}
