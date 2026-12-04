import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_drawing/path_drawing.dart';

/// The Google "G" mark for the sign-in button: the four-color artwork from
/// Google's sign-in branding guidelines, as path data on a 48 x 48 grid so
/// no third-party asset ships in the repo (and a patch can carry it).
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

  static const _blue =
      'M45.12 24.5c0-1.56-.14-3.06-.4-4.5H24v8.51h11.84c-.51 2.75-2.06 '
      '5.08-4.39 6.64v5.52h7.11c4.16-3.83 6.56-9.47 6.56-16.17z';
  static const _green =
      'M24 46c5.94 0 10.92-1.97 14.56-5.33l-7.11-5.52c-1.97 1.32-4.49 '
      '2.1-7.45 2.1-5.73 0-10.58-3.87-12.31-9.07H4.34v5.7C7.96 41.07 '
      '15.4 46 24 46z';
  static const _yellow =
      'M11.69 28.18C11.25 26.86 11 25.45 11 24s.25-2.86.69-4.18v-5.7H4.34'
      'C2.85 17.09 2 20.45 2 24c0 3.55.85 6.91 2.34 9.88l7.35-5.7z';
  static const _red =
      'M24 10.75c3.23 0 6.13 1.11 8.41 3.29l6.31-6.31C34.91 4.18 29.93 2 '
      '24 2 15.4 2 7.96 6.93 4.34 14.12l7.35 5.7c1.73-5.2 6.58-9.07 '
      '12.31-9.07z';

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _grid, size.height / _grid);
    void fill(String data, Color color) => canvas.drawPath(
      parseSvgPathData(data),
      Paint()..color = color,
    );
    fill(_blue, AppProviderColors.googleBlue);
    fill(_green, AppProviderColors.googleGreen);
    fill(_yellow, AppProviderColors.googleYellow);
    fill(_red, AppProviderColors.googleRed);
  }

  @override
  bool shouldRepaint(_GPainter oldDelegate) => false;
}
