import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The sliding selection pill behind the menu section chips.
///
/// It is placed from the selected chip's own measured rectangle, so it lands
/// on that chip in Arabic exactly as it does in English: the rectangle comes
/// from the layout, and the layout is already mirrored. [rect] is in the chip
/// row's own coordinate space; null (before the first measure) draws nothing.
///
/// Must be a child of the same [Stack] as the chips.
class MenuChipPill extends StatelessWidget {
  const MenuChipPill({required this.rect, super.key});

  final Rect? rect;

  @override
  Widget build(BuildContext context) {
    final rect = this.rect;
    if (rect == null) return const SizedBox.shrink();
    return AnimatedPositioned(
      duration: AppMotion.resolve(context, AppMotion.chipPill),
      curve: AppMotion.enter,
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: const IgnorePointer(
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: AppColors.primary,
            shape: StadiumBorder(),
          ),
        ),
      ),
    );
  }
}
