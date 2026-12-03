import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The Apple mark for the sign-in button, drawn as a path so no
/// third-party asset ships in the repo. Black on the white provider pill.
///
/// TODO(0.12): swap this hand-drawn mark for the official Apple artwork
/// when real Sign in with Apple wiring lands (Apple brand guidelines).
class AppleLogo extends StatelessWidget {
  const AppleLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(
      size: Size.square(AppSize.authProviderIcon),
      painter: _ApplePainter(),
    );
  }
}

class _ApplePainter extends CustomPainter {
  const _ApplePainter();

  @override
  void paint(Canvas canvas, Size size) {
    // drawn on a 24 x 24 grid, scaled to the icon size
    canvas.scale(size.width / 24, size.height / 24);
    final body = Path()
      ..moveTo(12, 7.6)
      ..cubicTo(10.9, 7, 9.1, 6.6, 7.7, 8)
      ..cubicTo(5.5, 10.1, 6.6, 15, 8.3, 17.8)
      ..cubicTo(9.1, 19.2, 10.3, 20.4, 11.3, 20)
      ..cubicTo(11.8, 19.8, 12.2, 19.6, 12.7, 19.8)
      ..cubicTo(13.8, 20.3, 14.9, 19.3, 15.7, 17.9)
      ..cubicTo(16.3, 16.9, 16.7, 16, 16.9, 15.3)
      ..cubicTo(15.2, 14.5, 14.7, 11.9, 16.5, 10.5)
      ..cubicTo(15.3, 8.8, 13.1, 7.1, 12, 7.6)
      ..close();
    final leaf = Path()
      ..moveTo(12.3, 5.9)
      ..cubicTo(12.2, 4.3, 13.5, 3, 15.2, 2.9)
      ..cubicTo(15.3, 4.6, 14, 5.9, 12.3, 5.9)
      ..close();
    final paint = Paint()..color = AppColors.textPrimary;
    canvas
      ..drawPath(body, paint)
      ..drawPath(leaf, paint);
  }

  @override
  bool shouldRepaint(_ApplePainter oldDelegate) => false;
}
