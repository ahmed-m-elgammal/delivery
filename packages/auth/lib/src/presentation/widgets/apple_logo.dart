import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_drawing/path_drawing.dart';

/// The Apple mark for the sign-in button, as path data on a 24 x 24 grid so
/// no third-party asset ships in the repo. Black on the white provider pill.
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

  static const _body =
      'M12.152 6.896c-.948 0-2.415-1.078-3.96-1.04-2.04.027-3.91 1.183-4.961 '
      '3.014-2.117 3.675-.546 9.103 1.519 12.09 1.013 1.454 2.208 3.09 3.792 '
      '3.039 1.52-.065 2.09-.987 3.935-.987 1.831 0 2.35.987 3.96.948 '
      '1.637-.026 2.676-1.48 3.676-2.948 1.156-1.688 1.636-3.325 '
      '1.662-3.415-.039-.013-3.182-1.221-3.22-4.857-.026-3.04 2.48-4.494 '
      '2.597-4.559-1.429-2.09-3.623-2.324-4.39-2.376-2-.156-3.675 1.09-4.61 '
      '1.09z';
  static const _leaf =
      'M15.53 3.83c.843-1.012 1.4-2.427 1.245-3.83-1.207.052-2.662.805-3.532 '
      '1.818-.78.896-1.454 2.338-1.273 3.714 1.338.104 2.715-.688 3.559-1.701';

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _grid, size.height / _grid);
    final paint = Paint()..color = AppColors.textPrimary;
    canvas
      ..drawPath(parseSvgPathData(_body), paint)
      ..drawPath(parseSvgPathData(_leaf), paint);
  }

  @override
  bool shouldRepaint(_ApplePainter oldDelegate) => false;
}
