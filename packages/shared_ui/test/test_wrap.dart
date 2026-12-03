import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

Widget wrapForTest(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double width = 400,
  double textScale = 1,
}) {
  // goldens must render the real brand theme, not the M3 default
  return MaterialApp(
    theme: AppTheme.light(),
    home: Directionality(
      textDirection: direction,
      child: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 800),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: Center(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  );
}
