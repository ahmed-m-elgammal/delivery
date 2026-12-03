import 'package:material_ui/material_ui.dart';

/// Design tokens (AGENTS.md rule 2): every color, text style, spacing,
/// radius and duration comes from here, never hardcoded in widgets.
abstract final class AppColors {
  static const Color primary = Color(0xFF0E7A3D);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF121212);
  static const Color error = Color(0xFFB3261E);
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
}

/// Fixed sizes: tap targets, spinner sizes and stroke widths (rule 2).
abstract final class AppSize {
  static const double tapTarget = 48;
  static const double spinner = 24;
  static const double spinnerStroke = 2;
}

abstract final class AppIconSize {
  static const double stateScreen = 48;
}

abstract final class AppDuration {
  static const Duration short = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration long = Duration(milliseconds: 500);
}

abstract final class AppFontWeights {
  static const FontWeight emphasis = FontWeight.bold;
}

abstract final class AppTheme {
  static ThemeData light() => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      error: AppColors.error,
    ),
  );

  static ThemeData dark() => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.dark,
      error: AppColors.error,
    ),
  );
}
