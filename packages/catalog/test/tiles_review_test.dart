import 'package:catalog/catalog.dart';
import 'package:catalog/src/presentation/widgets/category_tiles.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_harness/test_harness.dart';

/// The home row as it ships: the real tile widget, the real labels from the
/// ARB, at row size on a 3x screen. Each 56 px tile therefore draws from its
/// own 168 px file with no upscaling, so what is reviewed is what is painted.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> shot(
    WidgetTester tester, {
    required Locale locale,
    required String name,
  }) async {
    tester.view.physicalSize = const Size(2400, 660);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          debugShowCheckedModeBanner: false,
          theme: brandTestTheme(),
          localizationsDelegates: CatalogLocalizations.localizationsDelegates,
          supportedLocales: CatalogLocalizations.supportedLocales,
          home: const Material(
            key: ValueKey('tiles-review'),
            color: AppColors.background,
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: CategoryTiles(tiles: HomeCategory.browseRow),
              ),
            ),
          ),
        ),
      );
      for (final category in HomeCategory.browseRow) {
        await precacheImage(
          AssetImage(
            'assets/categories/${category.name}.png',
            package: 'shared_ui',
          ),
          tester.element(find.byType(Navigator)),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump();
    // captured above the view's pixel-ratio transform, so the PNG holds the
    // device pixels a 3x phone paints: each 56 px tile at its own 168 px
    await expectLater(
      find.byType(Directionality).first,
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets(
    'tiles review en',
    (t) => shot(t, locale: const Locale('en'), name: 'tiles_row_en'),
  );
  testWidgets(
    'tiles review ar',
    (t) => shot(t, locale: const Locale('ar'), name: 'tiles_row_ar'),
  );
}
