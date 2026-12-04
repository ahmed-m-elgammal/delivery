import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The Google "G" mark for the sign-in button: the four-color artwork from
/// Google's sign-in branding guidelines, as Path commands on a 48 x 48 grid
/// (converted once from the published SVG path data: lines and cubic curves
/// only). Drawn in code so no asset or package ships and a patch can carry it.
/// The Google logo remains Google's trademark; use follows their branding
/// guidelines for sign-in buttons.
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

  static const _grid = 48.0;

  static Path bluePath() => Path()
    ..moveTo(45.12, 24.5)
    ..cubicTo(45.12, 22.94, 44.98, 21.44, 44.72, 20)
    ..lineTo(24, 20)
    ..lineTo(24, 28.51)
    ..lineTo(35.84, 28.51)
    ..cubicTo(35.33, 31.26, 33.78, 33.59, 31.45, 35.15)
    ..lineTo(31.45, 40.67)
    ..lineTo(38.56, 40.67)
    ..cubicTo(42.72, 36.84, 45.12, 31.2, 45.12, 24.5)
    ..close();
  static Path greenPath() => Path()
    ..moveTo(24, 46)
    ..cubicTo(29.94, 46, 34.92, 44.03, 38.56, 40.67)
    ..lineTo(31.45, 35.15)
    ..cubicTo(29.48, 36.47, 26.96, 37.25, 24, 37.25)
    ..cubicTo(18.27, 37.25, 13.42, 33.38, 11.69, 28.18)
    ..lineTo(4.34, 28.18)
    ..lineTo(4.34, 33.88)
    ..cubicTo(7.96, 41.07, 15.4, 46, 24, 46)
    ..close();
  static Path yellowPath() => Path()
    ..moveTo(11.69, 28.18)
    ..cubicTo(11.25, 26.86, 11, 25.45, 11, 24)
    ..cubicTo(11, 22.55, 11.25, 21.14, 11.69, 19.82)
    ..lineTo(11.69, 14.12)
    ..lineTo(4.34, 14.12)
    ..cubicTo(2.85, 17.09, 2, 20.45, 2, 24)
    ..cubicTo(2, 27.55, 2.85, 30.91, 4.34, 33.88)
    ..lineTo(11.69, 28.18)
    ..close();
  static Path redPath() => Path()
    ..moveTo(24, 10.75)
    ..cubicTo(27.23, 10.75, 30.13, 11.86, 32.41, 14.04)
    ..lineTo(38.72, 7.73)
    ..cubicTo(34.91, 4.18, 29.93, 2, 24, 2)
    ..cubicTo(15.4, 2, 7.96, 6.93, 4.34, 14.12)
    ..lineTo(11.69, 19.82)
    ..cubicTo(13.42, 14.62, 18.27, 10.75, 24, 10.75)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _grid, size.height / _grid);
    void fill(Path path, Color color) =>
        canvas.drawPath(path, Paint()..color = color);
    fill(bluePath(), AppProviderColors.googleBlue);
    fill(greenPath(), AppProviderColors.googleGreen);
    fill(yellowPath(), AppProviderColors.googleYellow);
    fill(redPath(), AppProviderColors.googleRed);
  }

  @override
  bool shouldRepaint(_GPainter oldDelegate) => false;
}
