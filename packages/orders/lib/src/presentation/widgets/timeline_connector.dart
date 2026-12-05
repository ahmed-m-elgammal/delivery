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
///
/// The growing fill is painted, not laid out: a fractional box with a
/// factor of zero asks for an infinite height while the timeline measures
/// its rows ([IntrinsicHeight]), which trips a layout assertion on the
/// screen the moment motion is on. A painter has no intrinsic height.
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
        builder: (context, value, child) => CustomPaint(
          painter: _ConnectorFill(fraction: value, color: AppColors.primary),
        ),
      ),
    );
  }
}

/// Paints the reached part of the connector from the top down.
class _ConnectorFill extends CustomPainter {
  const _ConnectorFill({required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (fraction <= 0) return;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height * fraction),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ConnectorFill old) =>
      old.fraction != fraction || old.color != color;
}
