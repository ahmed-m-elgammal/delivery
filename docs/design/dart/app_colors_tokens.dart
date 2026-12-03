// GENERATED from docs/design/tokens.json (brand v2, light mode).
// Edit tokens.json, verify with tools/check_contrast.py, then update this file.
// Drop-in replacement for the AppColors block in core/theme (AGENTS.md rule 2).
import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  /// brand primary: buttons, links, active states, brand icon (crimson, distinct from Talabat orange-red)
  static const Color primary = Color(0xFFBE123C);

  /// pressed/hover state, headings accent, gradient end
  static const Color primaryDeep = Color(0xFF9F1239);

  /// selected container, chip and badge background
  static const Color primarySoft = Color(0xFFFFE4E6);

  /// text and icons on primary
  static const Color onPrimary = Color(0xFFFFFFFF);

  /// text and icons on primarySoft
  static const Color onPrimarySoft = Color(0xFF881337);

  /// decorative only: gradients, illustrations, loading shimmer. Never text, never the only indicator of a control.
  static const Color accent = Color(0xFFF43F5E);

  /// decorative fills, avatar placeholders, map water
  static const Color accentSoft = Color(0xFFFECDD3);

  /// app background, warm light base
  static const Color background = Color(0xFFFAF6F5);

  /// cards, sheets, dialogs
  static const Color surface = Color(0xFFFFFFFF);

  /// grouped/inset surfaces, banners
  static const Color surfaceAlt = Color(0xFFFFE4E6);

  /// decorative dividers and card outlines (not a control boundary)
  static const Color border = Color(0xFFF5E4E1);

  /// focused input border, selected outline, any border that is the only control indicator
  static const Color controlBorder = Color(0xFFE11D48);

  /// body and headline text
  static const Color textPrimary = Color(0xFF1C1917);

  /// captions, hints, secondary text
  static const Color textSecondary = Color(0xFF57534E);

  /// text on dark/brand fills
  static const Color textInverse = Color(0xFFFFFFFF);

  /// success fill
  static const Color success = Color(0xFF15803D);

  /// text/icons on success
  static const Color onSuccess = Color(0xFFFFFFFF);

  /// success container
  static const Color successSoft = Color(0xFFDCFCE7);

  /// text/icons on successSoft
  static const Color onSuccessSoft = Color(0xFF14532D);

  /// warning fill
  static const Color warning = Color(0xFF92400E);

  /// text/icons on warning
  static const Color onWarning = Color(0xFFFFFFFF);

  /// warning container
  static const Color warningSoft = Color(0xFFFEF3C7);

  /// text/icons on warningSoft
  static const Color onWarningSoft = Color(0xFF78350F);

  /// error fill (Material 3 error; kept distinct from brand crimson)
  static const Color error = Color(0xFFB3261E);

  /// text/icons on error
  static const Color onError = Color(0xFFFFFFFF);

  /// error container
  static const Color errorSoft = Color(0xFFFEE2E2);

  /// text/icons on errorSoft
  static const Color onErrorSoft = Color(0xFF7F1D1D);
}
