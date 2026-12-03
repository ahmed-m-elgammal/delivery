import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// Full-content previews of the cart screen in both languages (phone
/// width, taller than a phone so the whole scrolled page is visible),
/// compared against docs/wireframes/3-checkout.png before capture.
/// These PNGs are the screenshots sent to Ali for review
/// (screen-per-PR rule, Telegram 52201666), so they must render real
/// fonts and the real brand theme. The empty-state previews ship with
/// the screen (Ali 52390653).
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pump(
    WidgetTester tester,
    Locale locale, {
    required bool empty,
    required Size size,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...CartLocalizations.localizationsDelegates,
          ...CatalogLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CartLocalizations.supportedLocales,
        home: CartScreen(
          cartRepository: empty
              ? InMemoryCartRepository()
              : InMemoryCartRepository.fixture(),
          addressLine: locale.languageCode == 'ar'
              ? 'شارع السلام، عمارة 12، الدور 3'
              : 'El Salam St, building 12, floor 3',
          etaLine: locale.languageCode == 'ar'
              ? 'العريش · 8 دقايق'
              : 'Al Arish · 8 min away',
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> preview(WidgetTester tester, Locale locale, String name) async {
    // taller than a phone so address card, map, items, fees, promo,
    // payment and the place-order button all fit one capture
    await pump(tester, locale, empty: false, size: const Size(1170, 4200));
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  Future<void> emptyPreview(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    await pump(tester, locale, empty: true, size: const Size(1170, 2532));
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('cart preview English', (tester) async {
    await preview(tester, const Locale('en'), 'cart_en');
  });

  testWidgets('cart preview Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'cart_ar');
  });

  testWidgets('cart empty preview English', (tester) async {
    await emptyPreview(tester, const Locale('en'), 'cart_empty_en');
  });

  testWidgets('cart empty preview Arabic', (tester) async {
    await emptyPreview(tester, const Locale('ar'), 'cart_empty_ar');
  });
}
