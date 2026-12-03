import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/cart_localizations.dart';

/// The wireframe's dashed map box (3-checkout: "map · dropped pin")
/// rendered as a placeholder until the location module lands.
class DashedMapPlaceholder extends StatelessWidget {
  const DashedMapPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(),
      child: SizedBox(
        height: AppSize.mapPlaceholder,
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.near_me_outlined,
              color: AppColors.textSecondary,
              size: AppIconSize.vendorTile,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              CartLocalizations.of(context).mapPlaceholder,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const dashWidth = 6.0;
    const dashGap = 4.0;
    final paint = Paint()
      ..color = AppColors.textSecondary
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect,
      const Radius.circular(AppRadius.md),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0, metric.length)),
          paint,
        );
        distance = next + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => false;
}
