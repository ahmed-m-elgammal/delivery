import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:test_harness/test_harness.dart';

/// Screenshots of the offers popup over the home screen in both languages
/// (screen-per-PR rule, Telegram 52201666).
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(WidgetTester tester, Locale locale, String name) async {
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
            ...OrdersLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          home: HomeScreen(
            repository: const FakeCatalogRepository(),
            ordersRepository: InMemoryOrdersRepository(),
            onApplyPromoCode: (_) {},
            offerPopup: OfferPopupViewModel(const FakeOfferRepository.sample()),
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
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(Navigator),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('offer popup English', (tester) async {
    await preview(tester, const Locale('en'), 'offer_popup_en');
  });

  testWidgets('offer popup Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'offer_popup_ar');
  });
}
