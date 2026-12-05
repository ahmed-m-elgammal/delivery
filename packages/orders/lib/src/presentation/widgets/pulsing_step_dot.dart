import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Marks the step a part is on right now: the icon in the timeline, the
/// status pill on the part card. [active] is what decides whether it
/// breathes, so a finished or cancelled part sits still.
///
/// Motion off (a reduced-motion user, or a test) returns [child] untouched,
/// which is why the goldens keep the pixels they already had.
class PulsingStepDot extends StatefulWidget {
  const PulsingStepDot({required this.child, this.active = true, super.key});

  final Widget child;
  final bool active;

  @override
  State<PulsingStepDot> createState() => _PulsingStepDotState();
}

class _PulsingStepDotState extends State<PulsingStepDot>
    with SingleTickerProviderStateMixin {
  /// How far the marker grows at the top of the pulse. It belongs in
  /// AppMotion with the other motion tokens; it is local until the Wave 2
  /// tokens land, so this branch does not touch a file Wave 1 is editing.
  static const double _pulseScale = 1.08;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.splashFade,
  );
  late final Animation<double> _scale = Tween<double>(
    begin: 1,
    end: _pulseScale,
  ).animate(CurvedAnimation(parent: _controller, curve: AppMotion.enter));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(PulsingStepDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _sync();
  }

  void _sync() {
    final playing = widget.active && AppMotion.on(context);
    if (playing) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else {
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || !AppMotion.on(context)) return widget.child;
    return ScaleTransition(scale: _scale, child: widget.child);
  }
}
