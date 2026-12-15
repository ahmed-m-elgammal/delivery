import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The tracker on the narrowest phone at the largest text scale, which is where
/// a label used to be broken inside a word: "To resta / urant" and
/// "Delivere / d" at 320 points and 1.3.
///
/// A Text that cannot fit a word breaks it, so the label has to be given a
/// shape that shrinks the whole word instead. Four frames, and the words are
/// the rider's own, because those are the longest in the app.
void main() {
  setUpAll(loadBrandFonts);

  const labels = {
    'en': ['To restaurant', 'Picked up', 'Delivered'],
    'ar': ['للمطعم', 'استلمت', 'سلّمت'],
  };

  Future<void> frame(WidgetTester t, String language) async {
    await t.pumpWidget(
      MaterialApp(
        locale: Locale(language),
        theme: brandTestTheme(),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 200),
            textScaler: TextScaler.linear(1.3),
          ),
          child: Scaffold(
            body: Padding(
              // The width the tracker really gets: a 320-point phone, the
              // screen's 16-point margin and the order card's own 16. At the
              // screen's width alone the words still fit and the frame would
              // not catch anything.
              padding: const EdgeInsets.all(32),
              child: AppStepTracker(
                steps: labels[language]!,
                done: 1,
                active: 1,
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  for (final language in labels.keys) {
    testWidgets('step tracker 320 at 1.3, $language', (t) async {
      await frame(t, language);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/app_step_tracker_320_$language.png'),
      );
    });
  }
}
