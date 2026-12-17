import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Where a pin's name sits relative to its dot.
///
/// Below is the preference. The others exist because a name that cannot go
/// below must be able to go somewhere: in a town centre two shops are often
/// stacked vertically, and an 18 px name under the upper dot reaches into the
/// lower one's space.
enum PinLabelSlot { below, above, right, left }

/// The name's own style, so the map can measure the width of a label before it
/// draws one: whether two labels collide depends on how wide the text is.
TextStyle? labelStyle(BuildContext context) =>
    Theme.of(context).textTheme.labelSmall?.copyWith(
      color: AppColors.textPrimary,
    );

/// One shop on the map: a dot, and its name when there is room for one.
///
/// The dot is the pin. It sits at a fixed place in the widget's box whatever
/// the name is doing, so a name that moves to another side never moves the
/// shop it belongs to, and a name that is dropped leaves the dot exactly where
/// it was.
///
/// The box is big enough for a name on any side of the dot. Nothing in it takes
/// a tap: the map resolves a tap against the pins' own points, because a box
/// this size swallowing taps is what opened the wrong shop.
class VendorMapPin extends StatelessWidget {
  const VendorMapPin({
    super.key,
    required this.label,
    required this.closed,
    required this.selected,
    this.slot,
    this.labelWidth = 112,
  });

  final String label;
  final bool closed;
  final bool selected;

  /// Where the name draws, or null for a bare dot.
  final PinLabelSlot? slot;

  /// How wide the name draws, measured by the map so the collision test and
  /// what is painted are the same rectangle.
  final double labelWidth;

  static const dot = 20.0;
  static const gap = 2.0;
  static const labelHeight = 18.0;

  /// The box the marker occupies: wide enough for a name beside the dot, tall
  /// enough for one above it.
  static const width = 260.0;
  static const height = 90.0;

  /// The dot's centre inside the box, which is the box's own centre, so the
  /// marker's alignment puts the dot on the shop's point.
  static const dotCentre = Offset(width / 2, height / 2);

  /// Where a name of [labelWidth] draws for [slot], in box coordinates.
  static Rect labelRect(PinLabelSlot slot, double labelWidth) {
    final x = dotCentre.dx;
    final y = dotCentre.dy;
    return switch (slot) {
      PinLabelSlot.below => Rect.fromLTWH(
        x - labelWidth / 2,
        y + dot / 2 + gap,
        labelWidth,
        labelHeight,
      ),
      PinLabelSlot.above => Rect.fromLTWH(
        x - labelWidth / 2,
        y - dot / 2 - gap - labelHeight,
        labelWidth,
        labelHeight,
      ),
      PinLabelSlot.right => Rect.fromLTWH(
        x + dot / 2 + gap,
        y - labelHeight / 2,
        labelWidth,
        labelHeight,
      ),
      PinLabelSlot.left => Rect.fromLTWH(
        x - dot / 2 - gap - labelWidth,
        y - labelHeight / 2,
        labelWidth,
        labelHeight,
      ),
    };
  }

  /// The dot's own rectangle, in box coordinates.
  static Rect get dotRect => Rect.fromCenter(
    center: dotCentre,
    width: dot,
    height: dot,
  );

  @override
  Widget build(BuildContext context) {
    final label = slot == null ? null : labelRect(slot!, labelWidth);
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: dotRect.left,
            top: dotRect.top,
            child: Container(
              width: dot,
              height: dot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // a closed shop is the one a customer needs to spot and skip,
                // so it is a solid muted pin rather than a pale outline that
                // disappears into the map, and its ring is white like an open
                // pin's so it reads as a pin that happens to be shut
                color: closed ? AppColors.textSecondary : AppColors.primary,
                border: Border.all(
                  color: selected ? AppColors.textPrimary : AppColors.onPrimary,
                  width: selected ? 3 : 2,
                ),
              ),
            ),
          ),
          if (label != null)
            Positioned(
              left: label.left,
              top: label.top,
              width: label.width,
              height: label.height,
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      this.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle(context),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
