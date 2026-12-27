import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test_harness/test_harness.dart';

/// The search screen with the remembered words on it (idea 10), in both
/// languages: four chips under a "Recent" heading, with Clear beside it. Kept
/// as a golden because the block is small enough that a one-line change to its
/// spacing would go unnoticed without a picture.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(WidgetTester tester, Locale locale, String name) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    const store = PrefsRecentSearches();
    // the words a customer reading this language would actually have searched:
    // an Arabic screenshot full of English words proves the geometry and
    // nothing about how an Arabic word sits in a chip
    final words = locale.languageCode == 'ar'
        ? ['كشري', 'مخبز', 'كريب', 'شاورما']
        : ['koshary', 'bakery', 'crepe', 'shawarma'];
    await tester.runAsync(() async {
      for (final word in words) {
        await store.record(word);
      }
    });
    final model = SearchViewModel(
      repository: const FakeDishSearchRepository(),
      recent: store,
    );
    addTearDown(model.dispose);
    await model.loadRecent();
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: CatalogLocalizations.localizationsDelegates,
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: SearchScreen(
          repository: model.repository,
          viewModel: model,
          onOpenVendor: (_) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(SearchScreen),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('search with recent words, English', (tester) async {
    await preview(tester, const Locale('en'), 'search_recent_en');
  });

  testWidgets('search with recent words, Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'search_recent_ar');
  });
}
