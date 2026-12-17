import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    String query = '',
    bool badge = false,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    const catalog = FakeCatalogRepository();
    final vendors = (await tester.runAsync(catalog.fetchHome))!.vendors;
    final cart = InMemoryCartRepository();
    if (badge) {
      final page = (await tester.runAsync(
        () => catalog.fetchVendor(vendors.first.id),
      ))!;
      cart.addItem(vendors.first, page.products.first, quantity: 2);
    }
    final model = SearchViewModel(
      repository: const FakeDishSearchRepository(),
      vendors: vendors,
    );
    addTearDown(model.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: CatalogLocalizations.localizationsDelegates,
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: SearchScreen(
          repository: model.repository,
          viewModel: model,
          cart: cart.cart,
          onViewCart: () {},
          onOpenVendor: (_) {},
        ),
      ),
    );
    if (query.isNotEmpty) {
      await tester.enterText(find.byType(TextField), query);
      tester.testTextInput.hide();
      // Fake catalogue reads take AppDuration.medium per vendor.
      for (var i = 0; i < vendors.length + 4; i++) {
        await tester.pump(AppDuration.medium);
      }
      expect(model.loading, isFalse);
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  for (final (language, query) in [('en', 'chicken'), ('ar', 'فراخ')]) {
    final locale = Locale(language);
    testWidgets('typed search with a live cart badge $language', (
      tester,
    ) async {
      await preview(
        tester,
        locale,
        'search_$language',
        query: query,
        badge: true,
      );
    });
    testWidgets('idle search with real catalogue chips $language', (
      tester,
    ) async {
      await preview(tester, locale, 'search_prompt_$language');
    });
    testWidgets('completed search with no results $language', (tester) async {
      await preview(
        tester,
        locale,
        'search_no_results_$language',
        query: 'zzz',
      );
    });
  }
}
