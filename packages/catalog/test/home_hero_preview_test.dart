import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/category_tiles.dart';
import 'package:core/core.dart';
import 'package:orders/orders_testing.dart';
import 'package:orders/orders.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// Home hero previews (tasks 5.1) for a returning and a new customer,
/// both languages, phone and tablet.
/// These PNGs are the screenshots sent to Ali for review
/// (screen-per-PR rule, Telegram 52201666), so they must render real
/// fonts and the real brand theme.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    // tablet previews pass 2502 px wide (834 logical, Ali 52780749)
    required FakeCustomer customer,
    Size size = const Size(1170, 2532),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    // runAsync so the header mark PNG decodes with real I/O before the
    // capture
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...CatalogLocalizations.localizationsDelegates,
            ...OrdersLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          home: HomeScreen(
            repository: FakeCatalogRepository(customer: customer),
            ordersRepository: InMemoryOrdersRepository(),
          ),
        ),
      );
      await precacheImage(
        const AssetImage(
          'assets/brand/marketak_icon.png',
          package: 'shared_ui',
        ),
        tester.element(find.byType(Navigator)),
      );
      // The standard demo has the two vendor groups. Decode their bundled
      // variants at this view's DPR before capturing the row.
      for (final category in [HomeCategory.restaurants, HomeCategory.market]) {
        await precacheImage(
          AssetImage(
            'assets/categories/${category.name}.png',
            package: 'shared_ui',
          ),
          tester.element(find.byType(Navigator)),
        );
      }
      // fixture repository resolves after AppDuration.medium
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    final strip = find.byType(CategoryTiles);
    final bounds = tester.getRect(strip);
    final first = find
        .descendant(of: strip, matching: find.byType(AppImage))
        .first;
    final image = tester.getRect(first);
    final rtl = locale.languageCode == 'ar';
    final startGap = rtl
        ? bounds.right - image.right
        : image.left - bounds.left;
    expect(startGap, closeTo(AppSpacing.sm + AppSpacing.xs, AppSpacing.xs));
    expect(
      find.descendant(of: strip, matching: find.byType(AppCard)),
      findsNWidgets(2),
    );
    final l10n = CatalogLocalizations.of(tester.element(strip));
    for (final subtitle in [
      l10n.categoryRestaurantsSubtitle,
      l10n.categoryMarketSubtitle,
    ]) {
      expect(
        find.descendant(of: strip, matching: find.text(subtitle)),
        findsOneWidget,
      );
    }
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  const tablet = Size(2502, 2532);

  for (final (customer, tag) in [
    (FakeCustomer.returning, 'returning'),
    (FakeCustomer.newcomer, 'newcomer'),
  ]) {
    for (final lang in ['en', 'ar']) {
      testWidgets('home hero $tag $lang', (tester) async {
        await preview(
          tester,
          Locale(lang),
          'home_hero_${tag}_$lang',
          customer: customer,
        );
      });
      testWidgets('home hero $tag $lang tablet', (tester) async {
        await preview(
          tester,
          Locale(lang),
          'home_hero_${tag}_tablet_$lang',
          customer: customer,
          size: tablet,
        );
      });
    }
  }
}
