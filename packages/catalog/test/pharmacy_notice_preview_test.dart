import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/pharmacy_notice.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The notice a pharmacy's page carries, at the width a 360 dp phone gives it:
/// the page pads it by [AppSpacing.md] on each side, so the notice has 328 to
/// live in. English and Arabic, so the one visual thing 0341 adds can be
/// reviewed as a picture instead of inferred from a passing test.
Widget _scene(Locale locale) => MaterialApp(
  theme: brandTestTheme(),
  locale: locale,
  localizationsDelegates: const [
    ...CatalogLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CatalogLocalizations.supportedLocales,
  home: Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: const [PharmacyNotice()],
      ),
    ),
  ),
);

void main() {
  setUpAll(loadBrandFonts);

  Future<void> shot(WidgetTester tester, String name, Locale locale) async {
    // the surface is the phone, not the 800x600 default: a golden that is
    // mostly empty space is a picture nobody can read the notice out of
    tester.view.physicalSize = const Size(360, 120);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_scene(locale));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('the pharmacy notice, English', (tester) async {
    await shot(tester, 'pharmacy_notice_en', const Locale('en'));
  });

  testWidgets('the pharmacy notice, Arabic', (tester) async {
    await shot(tester, 'pharmacy_notice_ar', const Locale('ar'));
  });
}
