import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The rider screens' loading placeholder: two blocks of skeleton lines. One
/// widget for the orders list and the profile, so the two cannot drift.
class RiderSkeleton extends StatelessWidget {
  const RiderSkeleton({
    this.firstLines = 4,
    this.secondLines = 4,
    this.gap = AppSpacing.md,
    super.key,
  });

  final int firstLines;
  final int secondLines;
  final double gap;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(AppSpacing.md),
    children: [
      AppSkeletonLines(count: firstLines),
      SizedBox(height: gap),
      AppSkeletonLines(count: secondLines),
    ],
  );
}
