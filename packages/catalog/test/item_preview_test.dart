import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// Full-content previews of the item page in both languages, rendered with the
/// real brand theme and real fonts. These PNGs are the screenshots sent to Ali
/// for review (screen-per-PR rule, Telegram 52201666), so they must show what a
/// customer sees: a photo slot, the description, the choices with their
/// add-ons, the quantity, and the server's price on the button.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    // a still cannot wait for motion, and the add bar is captured at its final
    // size (AppMotion.turnOffForTests)
    AppMotion.turnOffForTests();
    addTearDown(AppMotion.turnOnForTests);
    // phone width, taller than a phone so the whole page is in one capture
    tester.view.physicalSize = const Size(1170, 3400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...CatalogLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          home: ItemScreen(
            vendor: FakeCatalogRepository.fixtureVendor,
            product: previewShawarma,
            cartRepository: InMemoryCartRepository(),
            // a preview has no server: the stand-in answers the shape of
            // price_item_line, and the choices shown are the ones the mapper
            // builds from the menu rows
            pricing: const PreviewPricing(),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('item page preview English', (tester) async {
    await preview(tester, const Locale('en'), 'item_en');
  });

  testWidgets('item page preview Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'item_ar');
  });
}
