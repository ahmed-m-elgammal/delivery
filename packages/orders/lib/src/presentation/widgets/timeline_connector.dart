import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The line between two steps of a part timeline.
///
/// [filled] means the steps above it have been reached, so the line carries
/// the brand color. On the way in it grows from the reached steps down to
/// the current one instead of snapping: a [TweenAnimationBuilder] on a
/// fraction, with the timing read from [AppMotion]. With motion off
/// (a reduced-motion user, or a test) it draws the finished line, which is
/// what the goldens capture.
class TimelineConnector extends StatelessWidget {
  const TimelineConnector({required this.filled, super.key});

  final bool filled;

  @override
  Widget build(BuildContext context) {
    final width = AppSpacing.xs / 2;
    if (!AppMotion.on(context)) {
      return Container(
        width: width,
        color: filled ? AppColors.primary : AppColors.border,
      );
    }
    return Container(
      width: width,
      color: AppColors.border,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: filled ? 1 : 0),
        duration: AppMotion.page,
        curve: AppMotion.enter,
        builder: (context, value, child) => Align(
          alignment: Alignment.topCenter,
          child: FractionallySizedBox(
            heightFactor: value,
            child: ColoredBox(color: AppColors.primary),
          ),
        ),
      ),
    );
  }
}
