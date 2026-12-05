import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Count or dot badge anchored to a child, for carts and notifications.
///
/// The control bumps once whenever [count] changes, so an add-to-cart is seen
/// even when the eye is on the product and not on the corner of the screen.
/// The bump is skipped for a reduced-motion user and in tests (AppMotion).
class AppBadge extends StatefulWidget {
  const AppBadge({required this.child, this.count, super.key});

  final Widget child;

  /// Null shows a plain dot, a number shows the count.
  final int? count;

  @override
  State<AppBadge> createState() => _AppBadgeState();
}

class _AppBadgeState extends State<AppBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.badgePop,
    value: 1,
  );

  /// Up to [AppMotion.badgePopScale] and back down: a bump, not a bounce.
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1,
        end: AppMotion.badgePopScale,
      ).chain(CurveTween(curve: AppMotion.enter)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: AppMotion.badgePopScale,
        end: 1,
      ).chain(CurveTween(curve: AppMotion.exit)),
      weight: 60,
    ),
  ]).animate(_controller);

  @override
  void didUpdateWidget(AppBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count == oldWidget.count) return;
    // Resolve the duration here, not in build: motion off (reduced motion or
    // the test switch) gives Duration.zero, and the bump then never runs.
    final duration = AppMotion.resolve(context, AppMotion.badgePop);
    if (duration == Duration.zero) {
      _controller.value = 1;
      return;
    }
    _controller.duration = duration;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.count;
    return ScaleTransition(
      scale: _scale,
      child: count == null
          ? Badge(child: widget.child)
          : Badge.count(count: count, child: widget.child),
    );
  }
}
