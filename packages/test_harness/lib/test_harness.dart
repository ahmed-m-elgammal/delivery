/// Test-only harness so golden tests and the screenshots sent to Ali
/// render the real brand theme with real fonts. The flutter_test default
/// font (Ahem) draws every glyph as a box, and a bare MaterialApp uses
/// the M3 default theme - neither shows what the app looks like.
library;

export 'src/recorded_postgrest.dart';

import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show BuildContext, ImageProvider, precacheImage;
import 'package:material_ui/material_ui.dart';

bool _fontsLoaded = false;

/// Prevents an asset preview from capturing whatever a previous test left in
/// Flutter's image cache, which made the Arabic offline frame draw badges that
/// the English frame did not.
Future<void> precacheGoldenImages(
  BuildContext context,
  Iterable<ImageProvider<Object>> images,
) async {
  for (final image in images) {
    await precacheImage(image, context);
  }
}

/// Loads Roboto (Latin), Noto Sans Arabic and Cairo (the splash face) from
/// this package's fonts.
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
  await add('NotoSansArabic', 'NotoSansArabic-Regular.ttf');
  await add('NotoSansArabic', 'NotoSansArabic-Bold.ttf');
  // The splash copy sets Cairo by name (AppTypography.brandFamily), so the
  // family has to be loadable or the golden draws missing-glyph boxes.
  await add('Cairo', 'Cairo-Bold.ttf');
  await add('MaterialIcons', 'MaterialIcons-Regular.otf');
  // Apple's own button widget (sign_in_with_apple) draws its label with
  // `fontFamily: '.SF Pro Text'` and `inherit: false`, so no theme font can
  // stand in and every glyph resolves to a missing-glyph box in a golden. The
  // family only exists on an iPhone, so the harness registers a font under that
  // name: the frames then show the real layout and readable text, in Noto Sans
  // Arabic rather than San Francisco. Noto rather than Roboto because the label
  // is one Text with one family and has to cover the Arabic frame too - with
  // Roboto registered, "Continue with Apple" drew correctly and the Arabic
  // frame was boxes. A layout golden is there to catch a moved row, not to
  // certify a typeface.
  await add('.SF Pro Text', 'NotoSansArabic-Regular.ttf');
  await add('.SF Pro Text', 'NotoSansArabic-Bold.ttf');
  _fontsLoaded = true;
}

/// The brand light theme with real font families: Roboto first, Noto
/// Sans Arabic as the fallback for Arabic glyphs.
ThemeData brandTestTheme() {
  final base = AppTheme.light();
  const fallback = ['NotoSansArabic'];
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'Roboto',
      fontFamilyFallback: fallback,
    ),
    primaryTextTheme: base.primaryTextTheme.apply(
      fontFamily: 'Roboto',
      fontFamilyFallback: fallback,
    ),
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
