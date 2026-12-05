import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Crimson gradient background for the login screen with faint outlined
/// category icons floating on it - the crimson re-do of Ali's blue
/// reference (Telegram 52207415). Pure decoration, no text.
class LoginBackground extends StatelessWidget {
  const LoginBackground({super.key});

  /// Faint floating icons: fractional position, size factor, rotation.
  static const _icons = [
    (Icons.shopping_bag_rounded, 0.08, 0.09, 1.0, -0.1),
    (Icons.bolt_rounded, 0.85, 0.11, 0.8, 0.2),
    (Icons.dinner_dining_rounded, 0.80, 0.21, 0.9, 0.0),
    (Icons.pedal_bike_rounded, 0.10, 0.23, 0.9, 0.0),
    (Icons.flatware_rounded, 0.05, 0.44, 0.9, 0.0),
    (Icons.lunch_dining_rounded, 0.88, 0.42, 1.0, 0.1),
    (Icons.apple, 0.14, 0.62, 1.0, -0.1),
    (Icons.coffee_rounded, 0.82, 0.60, 0.9, 0.0),
    (Icons.storefront_rounded, 0.08, 0.88, 1.1, 0.0),
    (Icons.auto_awesome_rounded, 0.88, 0.88, 0.8, 0.0),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final base = constraints.maxWidth * 0.11;
        return Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.primary, AppColors.primaryDeep],
                ),
              ),
            ),
            // deepen the lower half, like the reference's darker base
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.textPrimary.withValues(alpha: 0),
                    AppColors.textPrimary.withValues(alpha: 0.28),
                  ],
                ),
              ),
            ),
            CustomPaint(painter: _GlowPainter(), size: Size.infinite),
            for (final (icon, dx, dy, scale, tilt) in _icons)
              Positioned(
                left: constraints.maxWidth * dx,
                top: constraints.maxHeight * dy,
                child: Transform.rotate(
                  angle: tilt * math.pi,
                  child: Icon(
                    icon,
                    size: base * scale,
                    color: AppColors.onPrimary.withValues(alpha: 0.07),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Two large soft circles at the top, like the reference's glow.
class _GlowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppColors.accent.withValues(alpha: 0.16);
    canvas.drawCircle(
      Offset(size.width * 0.28, -size.height * 0.06),
      size.width * 0.62,
      paint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.55, size.height * 0.16),
      size.width * 0.34,
      paint,
    );
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) => false;
}
