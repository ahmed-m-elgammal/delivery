import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// One end of a job on the map: a dot, and the word for that end.
///
/// The word draws on the opposite side of the dot from the other end's word
/// (the pickup above, the drop below), so two ends a street apart never stack
/// their labels on top of each other - the case a collision planner would
/// solve with a whole screen's worth of measuring for two fixed words.
///
/// The box is fixed and the dot sits at its centre, which is the point the map
/// puts on the place. The label is drawn inside the same box, so it cannot be
/// clipped by the marker's own bounds.
///
/// Nothing here takes a tap. This map is a picture of the two places; the way
/// to each of them is the Directions button the stop's own card already has.
class RiderMapPin extends StatelessWidget {
  const RiderMapPin({
    super.key,
    required this.label,
    required this.dotColor,
    required this.labelAbove,
  });

  final String label;

  /// The dot's colour, from the theme: the two ends of a job have to be told
  /// apart at a glance, in both languages, without reading either word.
  final Color dotColor;

  /// Whether the word draws above the dot.
  final bool labelAbove;

  static const dot = 18.0;
  static const gap = 2.0;
  static const labelHeight = 18.0;

  /// Wide enough for the longest of the two words in either language, tall
  /// enough for a word above the dot and one below it.
  static const width = 120.0;
  static const height = 60.0;

  static const _centre = Offset(width / 2, height / 2);

  @override
  Widget build(BuildContext context) {
    final labelTop = labelAbove
        ? _centre.dy - dot / 2 - gap - labelHeight
        : _centre.dy + dot / 2 + gap;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned(
            left: _centre.dx - dot / 2,
            top: _centre.dy - dot / 2,
            child: Container(
              width: dot,
              height: dot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dotColor,
                border: Border.all(
                  color: AppColors.onPrimary,
                  width: AppSize.hairline * 2,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: labelTop,
            height: labelHeight,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: AppColors.textPrimary),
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
