import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/category_tiles.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// The home browse row is the four vendor types, each with its own photo and
/// a label in the customer's own language (Ali, 24 December 2026).
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pumpRow(WidgetTester tester, Locale locale) async {
    tester.view.physicalSize = const Size(1170, 900);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: CatalogLocalizations.localizationsDelegates,
        supportedLocales: CatalogLocalizations.supportedLocales,
        home: const Scaffold(
          body: CategoryTiles(tiles: HomeCategory.browseRow),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('home row English names the four types', (tester) async {
    await pumpRow(tester, const Locale('en'));
    for (final label in ['Restaurants', 'Market', 'Supermarket', 'Store']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('home row Arabic names the four types', (tester) async {
    await pumpRow(tester, const Locale('ar'));
    for (final label in ['مطاعم', 'ماركت', 'سوبر ماركت', 'محل']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });
}
