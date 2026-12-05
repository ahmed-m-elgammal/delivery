import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Press feedback for anything tappable: the child shrinks to
/// [AppMotion.pressScale] while a finger is down and [haptic] plays when the
/// finger lifts on it.
///
/// The [Listener] only watches pointers, so it never competes with the tap
/// inside [child]. A finger that travels further than [AppMotion.pressSlop]
/// is scrolling: the press is dropped and no haptic plays.
class AppPressable extends StatefulWidget {
  const AppPressable({
    required this.child,
    this.enabled = true,
    this.haptic,
    super.key,
  });

  final Widget child;

  /// False for a disabled control: no shrink and no haptic.
  final bool enabled;

  /// Played on release, after the child's own tap was accepted.
  final AppHaptic? haptic;

  @override
  State<AppPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<AppPressable> {
  bool _down = false;
  Offset? _origin;

  void _onDown(PointerDownEvent event) {
    if (!widget.enabled) return;
    _origin = event.position;
    setState(() => _down = true);
  }

  void _onMove(PointerMoveEvent event) {
    final origin = _origin;
    if (!_down || origin == null) return;
    if ((event.position - origin).distance <= AppMotion.pressSlop) return;
    _origin = null;
    setState(() => _down = false);
  }

  void _onUp(PointerUpEvent event) {
    _origin = null;
    if (!_down) return;
    setState(() => _down = false);
    widget.haptic?.fire();
  }

  void _onCancel(PointerCancelEvent event) {
    _origin = null;
    if (!_down) return;
    setState(() => _down = false);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _onDown,
      onPointerMove: _onMove,
      onPointerUp: _onUp,
      onPointerCancel: _onCancel,
      child: AnimatedScale(
        scale: _down ? AppMotion.pressScale : 1,
        duration: AppMotion.resolve(context, AppMotion.press),
        curve: AppMotion.pressCurve,
        child: widget.child,
      ),
    );
  }
}
