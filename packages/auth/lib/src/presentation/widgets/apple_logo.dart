import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The Apple mark for the sign-in button, as Path commands on a 24 x 24 grid
/// (converted once from the Simple Icons "apple" glyph, CC0 public domain:
/// lines and cubic curves only). Drawn in code so no asset or package ships.
/// Black on the white provider pill. The Apple logo is Apple's trademark and
/// is used under their Sign in with Apple button guidelines.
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

  static const _grid = 24.0;

  static Path bodyPath() => Path()
    ..moveTo(12.152, 6.896)
    ..cubicTo(11.204, 6.896, 9.737, 5.818, 8.192, 5.856)
    ..cubicTo(6.152, 5.883, 4.282, 7.039, 3.231, 8.87)
    ..cubicTo(1.114, 12.545, 2.685, 17.973, 4.75, 20.96)
    ..cubicTo(5.763, 22.414, 6.958, 24.05, 8.542, 23.999)
    ..cubicTo(10.062, 23.934, 10.632, 23.012, 12.477, 23.012)
    ..cubicTo(14.308, 23.012, 14.827, 23.999, 16.437, 23.96)
    ..cubicTo(18.074, 23.934, 19.113, 22.48, 20.113, 21.012)
    ..cubicTo(21.269, 19.324, 21.749, 17.687, 21.775, 17.597)
    ..cubicTo(21.736, 17.584, 18.593, 16.376, 18.555, 12.74)
    ..cubicTo(18.529, 9.7, 21.035, 8.246, 21.152, 8.181)
    ..cubicTo(19.723, 6.091, 17.529, 5.857, 16.762, 5.805)
    ..cubicTo(14.762, 5.649, 13.087, 6.895, 12.152, 6.895)
    ..close();
  static Path leafPath() => Path()
    ..moveTo(15.53, 3.83)
    ..cubicTo(16.373, 2.818, 16.93, 1.403, 16.775, 0)
    ..cubicTo(15.568, 0.052, 14.113, 0.805, 13.243, 1.818)
    ..cubicTo(12.463, 2.714, 11.789, 4.156, 11.97, 5.532)
    ..cubicTo(13.308, 5.636, 14.685, 4.844, 15.529, 3.831);

  /// The Apple art fills its 24 grid edge to edge, while the Google G sits
  /// inside its 48 grid (2 to 46). Drawn at the same box, the Apple mark then
  /// reads a head taller than the G beside it on the other sign-in pill, so it
  /// is drawn at the G's own ink height, centred in the same box (Ali, 25 Dec:
  /// "the apple icon not in the same height as google one").
  static const _inkScale = 44 / 48;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _grid * _inkScale;
    canvas
      ..translate(
        (size.width - _grid * scale) / 2,
        (size.height - _grid * scale) / 2,
      )
      ..scale(scale);
    final paint = Paint()..color = AppColors.textPrimary;
    canvas
      ..drawPath(bodyPath(), paint)
      ..drawPath(leafPath(), paint);
  }

  @override
  bool shouldRepaint(_ApplePainter oldDelegate) => false;
}
