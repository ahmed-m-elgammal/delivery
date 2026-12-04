import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// Search screen previews, English and Arabic: the typed query, results
/// with price, vendor and open or closed. The PNGs are the review
/// screenshots.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String query,
    String name,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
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
          home: SearchScreen(
            repository: const FakeDishSearchRepository(),
            onOpenVendor: (_) {},
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), query);
      await Future<void>.delayed(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('search English', (tester) async {
    await preview(tester, const Locale('en'), 'chicken', 'search_en');
  });

  testWidgets('search Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'فراخ', 'search_ar');
  });

  testWidgets('search with no query shows the prompt', (tester) async {
    await preview(tester, const Locale('en'), '', 'search_prompt_en');
  });
}
