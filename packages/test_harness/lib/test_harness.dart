/// Test-only harness so golden tests and the screenshots sent to Ali
/// render the real brand theme with real fonts. The flutter_test default
/// font (Ahem) draws every glyph as a box, and a bare MaterialApp uses
/// the M3 default theme - neither shows what the app looks like.
library;

export 'src/recorded_postgrest.dart';

import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

bool _fontsLoaded = false;

/// Loads the fonts the previews render in from this package's fonts: Cairo,
/// the brand UI family the theme names, Noto Sans Arabic as the fallback for a
/// glyph Cairo has no shape for, and Roboto.
/// Call once per test file (setUpAll) before pumping themed widgets.
Future<void> loadBrandFonts() async {
  if (_fontsLoaded) return;
  Future<void> add(String family, String file) async {
    ByteData data;
    try {
      // declared-asset path when this package is a dependency
      data = await rootBundle.load('packages/test_harness/fonts/$file');
    } catch (_) {
      // direct path when tests run with a package directory as cwd
      data = ByteData.sublistView(
        File('../test_harness/fonts/$file').readAsBytesSync(),
      );
    }
    await (FontLoader(family)..addFont(Future.value(data))).load();
  }

  await add('Roboto', 'Roboto-Regular.ttf');
  await add('Roboto', 'Roboto-Medium.ttf');
  await add('Roboto', 'Roboto-Bold.ttf');
  await add('Cairo', 'Cairo-Regular.ttf');
  await add('Cairo', 'Cairo-Medium.ttf');
  await add('Cairo', 'Cairo-Bold.ttf');
  await add('NotoSansArabic', 'NotoSansArabic-Regular.ttf');
  await add('NotoSansArabic', 'NotoSansArabic-Bold.ttf');
  await add('MaterialIcons', 'MaterialIcons-Regular.otf');
  _fontsLoaded = true;
}

/// A [MaterialApp.builder] that renders every text run at [scale].
///
/// MaterialApp builds its own MediaQuery from the view, so a text-scale
/// override has to sit inside its builder rather than around the app. 1.3 is
/// the largest scale the app promises to hold (AGENTS.md rule 2), so the
/// previews that prove a screen still reads at that size pass it here.
TransitionBuilder textScaleBuilder(double scale) => (context, child) =>
    MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
      ),
      child: child!,
    );

/// The brand light theme with real fonts: the family comes from
/// [AppTheme.light] (Cairo), and this adds Noto Sans Arabic as the fallback
/// for a glyph the family has no shape for.
ThemeData brandTestTheme() {
  final base = AppTheme.light();
  const fallback = ['NotoSansArabic'];
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamilyFallback: fallback),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamilyFallback: fallback),
  );
}

/// Scene for component goldens: brand theme, fixed width, padded column.
Widget brandScene(
  List<Widget> children, {
  required TextDirection direction,
  double width = 400,
}) {
  return MaterialApp(
    theme: brandTestTheme(),
    home: Directionality(
      textDirection: direction,
      child: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    ),
  );
}
