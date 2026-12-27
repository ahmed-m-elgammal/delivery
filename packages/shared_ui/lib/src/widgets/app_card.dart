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
    this.border,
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

  /// Edge colour of a card that needs to read on a background as light as it
  /// is. Null keeps the theme's card shape untouched; the radius still comes
  /// from the theme, so a bordered card and a plain one are the same card.
  final Color? border;

  /// Defaults to Clip.none (perf audit 5); pass Clip.antiAlias where a
  /// child actually bleeds past the rounded corners.
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding ?? const EdgeInsets.all(AppSpacing.md),
      child: child,
    );
    final edge = border;
    return Card(
      clipBehavior: clipBehavior,
      color: color,
      elevation: elevation,
      shape: edge == null ? null : _shape(context, edge),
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

  /// The theme's own card corners with a hairline edge, so a bordered card is
  /// the same card the rest of the screen draws, only outlined.
  ShapeBorder _shape(BuildContext context, Color border) {
    final shape = Theme.of(context).cardTheme.shape;
    final side = BorderSide(color: border, width: AppSize.hairline);
    if (shape is RoundedRectangleBorder) return shape.copyWith(side: side);
    return RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      side: side,
    );
  }
}
