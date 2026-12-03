import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:orders/orders_testing.dart';
import 'package:orders/orders.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// Full-content previews of the home screen in both languages (phone
/// width, taller than a phone so the whole scrolled screen is visible).
/// These PNGs are the screenshots sent to Ali for review
/// (screen-per-PR rule, Telegram 52201666), so they must render real
/// fonts and the real brand theme.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> promoPreview(
    WidgetTester tester,
    Locale locale,
    String name, {
    // tablet previews pass 2502 px wide (834 logical, Ali 52780749)
    Size size = const Size(1170, 2532),
  }) async {
    // taller than a phone so the full scrolled home fits one capture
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
            onApplyPromoCode: (_) {},
            repository: const FakeCatalogRepository(),
            ordersRepository: InMemoryOrdersRepository(),
            onTrackOrder: () {},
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
      // fixture repository resolves after AppDuration.medium
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    // tap the code promo, the snackbar confirms it (tasks 5.3)
    await tester.tap(find.byType(PageView));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('promo tap English', (tester) async {
    await promoPreview(tester, const Locale('en'), 'home_promo_tap_en');
  });

  testWidgets('promo tap Arabic', (tester) async {
    await promoPreview(tester, const Locale('ar'), 'home_promo_tap_ar');
  });
}
