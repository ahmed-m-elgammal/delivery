import 'package:catalog/catalog.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// The home placeholder is the first thing a customer sees while the
/// catalog loads, so it has to fit the narrowest phone: at 320px the
/// vendor-card chip row was 28px wider than the column it sits in and
/// painted past the card edge (found 6 Dec 2026). A RenderFlex overflow
/// throws during layout, so these fail if that layout regresses.
///
/// Each case also asserts the direction it renders in, so the Arabic
/// cases are really Arabic: without the localization delegates below,
/// MaterialApp falls back to English and an ar case would silently be a
/// second English case.
void main() {
  setUpAll(() async {
    await loadBrandFonts();
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  for (final locale in const [Locale('en'), Locale('ar')]) {
    for (final width in const [320.0, 360.0, 390.0]) {
      testWidgets(
        'home skeleton fits ${width.toInt()}px ${locale.languageCode}',
        (tester) async {
          tester.view.physicalSize = Size(width, 568);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              theme: brandTestTheme(),
              localizationsDelegates: const [
                ...CatalogLocalizations.localizationsDelegates,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: CatalogLocalizations.supportedLocales,
              home: const Scaffold(
                backgroundColor: AppColors.background,
                body: SafeArea(child: HomeSkeleton()),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(
            Directionality.of(tester.element(find.byType(HomeSkeleton))),
            locale.languageCode == 'ar'
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
        },
      );
    }
  }
}
