import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Standard surface container (AGENTS.md rule 3).
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.onTap,
    this.padding,
    this.color,
    this.elevation,
    this.clipBehavior = Clip.none,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  /// Card background; null uses the theme card color.
  final Color? color;

  /// Null keeps the theme's elevation. Pass 0 for a tonal card that is told
  /// apart by its fill alone, with no shadow edge (the profile redesign: no
  /// black borders, tonal filled cards).
  final double? elevation;

  /// Defaults to Clip.none (perf audit 5); pass Clip.antiAlias where a
  /// child actually bleeds past the rounded corners.
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding ?? const EdgeInsets.all(AppSpacing.md),
      child: child,
    );
    return Card(
      clipBehavior: clipBehavior,
      color: color,
      elevation: elevation,
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              // a card with a tap is a control, but a Card opens its own
              // semantics node: a role wrapped around it lands on an empty
              // node beside the words. Inside, the role reaches the node that
              // already carries the name and the tap
              child: Semantics(button: true, child: content),
            ),
    );
  }
}
