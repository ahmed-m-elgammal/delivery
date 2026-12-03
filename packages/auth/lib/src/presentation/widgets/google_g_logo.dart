import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The Google "G" mark for the sign-in button, drawn with the four
/// brand colors so no third-party asset ships in the repo.
class GoogleGLogo extends StatelessWidget {
  const GoogleGLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(
      size: Size.square(AppSize.authProviderIcon),
      painter: _GPainter(),
    );
  }
}

class _GPainter extends CustomPainter {
  const _GPainter();

  static const _red = AppProviderColors.googleRed;
  static const _yellow = AppProviderColors.googleYellow;
  static const _green = AppProviderColors.googleGreen;
  static const _blue = AppProviderColors.googleBlue;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.18;
    final radius = (size.width - stroke) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arc(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    const deg = math.pi / 180;
    // red: over the top, from the right shoulder to the left
    canvas.drawArc(rect, -105 * deg, -150 * deg, false, arc(_red));
    // yellow: lower-left segment
    canvas.drawArc(rect, 105 * deg, 60 * deg, false, arc(_yellow));
    // green: along the bottom to the right shoulder
    canvas.drawArc(rect, 15 * deg, 150 * deg, false, arc(_green));
    // blue: right side plus the horizontal bar into the center
    canvas.drawArc(rect, -45 * deg, 60 * deg, false, arc(_blue));
    canvas.drawRect(
      Rect.fromLTRB(
        center.dx,
        center.dy - stroke / 2,
        size.width - stroke * 0.1,
        center.dy + stroke / 2,
      ),
      Paint()..color = _blue,
    );
  }

  @override
  bool shouldRepaint(_GPainter oldDelegate) => false;
}
