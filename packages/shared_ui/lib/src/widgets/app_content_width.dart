import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Centers the child in a column capped at AppLayout.maxContentWidth
/// on wide screens (AppLayout.tabletBreakpoint and up); below the
/// breakpoint the child fills the screen unchanged (Ali 52780749).
/// Wrap screen bodies and floating bars, not full-bleed decoration.
class AppContentWidth extends StatelessWidget {
  const AppContentWidth({
    required this.child,
    this.fillHeight = true,
    super.key,
  });

  final Widget child;

  /// True (the default) for screen bodies: the widget takes the full
  /// height and the child lays out inside it. False for slots with
  /// loose height, like a bottomNavigationBar (the floating cart
  /// bar), where the widget must shrink to the child's natural
  /// height.
  final bool fillHeight;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < AppLayout.tabletBreakpoint) return child;
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: fillHeight ? null : 1.0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
        child: child,
      ),
    );
  }
}
