import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The column words, held at the top of the money list while it scrolls.
///
/// It paints the screen's own background, so a day line or a row passing under
/// it is covered instead of showing through. Its own file because the Done view
/// is at the 350-line cap (rule 4) and this is the one piece of it that is a
/// delegate rather than a screen.
class RiderDoneColumnHeadingBar extends SliverPersistentHeaderDelegate {
  RiderDoneColumnHeadingBar({
    required this.child,
    required this.extent,
    required this.color,
  });

  final Widget child;
  final double extent;
  final Color color;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ColoredBox(
    color: color,
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: child,
    ),
  );

  @override
  bool shouldRebuild(covariant RiderDoneColumnHeadingBar old) =>
      old.extent != extent || old.color != color || old.child != child;
}
