import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Sweeps one soft highlight band across its child while content loads
/// (tasks 5.21). The band is a shader over the child's own fills, so
/// skeletons paint plain token colors and this widget owns the motion.
///
/// One controller per loading screen, not one per block: the band
/// crosses the whole subtree and the [RepaintBoundary] keeps the
/// repaint inside it. With animations off (the system setting, preview
/// and golden tests) the child shows its plain fills and no ticker
/// runs, so captures stay stable.
class AppShimmer extends StatefulWidget {
  const AppShimmer({required this.child, super.key});

  /// Test and preview switch: widget tests and golden captures set it
  /// false in setUpAll so a pump that waits for the screen to settle
  /// does not wait on an endless sweep. The app never changes it; the
  /// system "remove animations" setting is honored separately through
  /// MediaQuery, and no skeleton is ever the only signal on a screen.
  static bool motionEnabled = true;

  final Widget child;

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppDuration.long * 2,
  );

  bool get _animates =>
      AppShimmer.motionEnabled && !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_animates) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The band travels from the start edge to the end edge, so it reads
  /// the same in Arabic as in English.
  double _x(double value) =>
      Directionality.of(context) == TextDirection.rtl ? -value : value;

  @override
  Widget build(BuildContext context) {
    if (!_animates) return widget.child;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            // -1.5 to 1.5 in alignment units, so the band enters and
            // leaves the box instead of popping at the edges.
            final shift = _controller.value * 3 - 1.5;
            return LinearGradient(
              begin: Alignment(_x(shift - 1), 0),
              end: Alignment(_x(shift + 1), 0),
              colors: const [
                AppColors.border,
                AppColors.surface,
                AppColors.border,
              ],
            ).createShader(bounds);
          },
          child: child,
        ),
      ),
    );
  }
}
