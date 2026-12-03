import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Full-screen crimson background for the splash: a radial glow that is
/// bright at the center and deep at the edges, with soft light rays
/// fanning out, in the direction of Ali's red splash reference
/// (Telegram 52207415). Pure decoration, no text.
class SplashBurstBackground extends StatelessWidget {
  const SplashBurstBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(
      painter: _BurstPainter(),
      size: Size.infinite,
    );
  }
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter();

  static const int _rayCount = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.42);
    final radius = math.max(size.width, size.height);

    final glow = Paint()
      ..shader = RadialGradient(
        colors: const [
          AppColors.accent,
          AppColors.primary,
          AppColors.primaryDeep,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawRect(Offset.zero & size, glow);

    final rayPaint = Paint()
      ..color = AppColors.onPrimary.withValues(alpha: 0.05)
      ..style = PaintingStyle.fill;
    const sweep = math.pi / _rayCount;
    for (var i = 0; i < _rayCount; i += 2) {
      final start = i * sweep;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..arcTo(
          Rect.fromCircle(center: center, radius: radius),
          start,
          sweep * 0.6,
          false,
        )
        ..close();
      canvas.drawPath(path, rayPaint);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) => false;
}
