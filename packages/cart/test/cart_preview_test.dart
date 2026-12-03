import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:promo/promo_testing.dart';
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
    String? note,
    String? promoCode,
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
          viewModel: () {
            final vm = CartViewModel(
              cartRepository: empty
                  ? InMemoryCartRepository()
                  : InMemoryCartRepository.fixture(),
              promoRepository: const FakePromoRepository(),
            );
            if (note != null) vm.setNote(note);
            return vm;
          }(),
          cartRepository: empty
              ? InMemoryCartRepository()
              : InMemoryCartRepository.fixture(),
          promoRepository: const FakePromoRepository(),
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
    if (promoCode != null) {
      // real flow: type the code, apply, let the fake validation land
      await tester.enterText(find.byType(TextField).first, promoCode);
      await tester.pump();
      final vm = tester.widget<CartScreen>(find.byType(CartScreen)).viewModel!;
      await tester.runAsync(() => vm.applyPromo(promoCode));
      // let the label float and the error fade in before capture
      await tester.pumpAndSettle();
    }
  }

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    // tablet previews pass 2502 px wide (834 logical, Ali 52780749)
    Size size = const Size(1170, 4200),
  }) async {
    // taller than a phone so address card, map, items, fees, promo,
    // payment and the place-order button all fit one capture
    await pump(tester, locale, empty: false, size: size);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  Future<void> emptyPreview(
    WidgetTester tester,
    Locale locale,
    String name, {
    Size size = const Size(1170, 2532),
  }) async {
    await pump(tester, locale, empty: true, size: size);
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

  Future<void> notePreview(
    WidgetTester tester,
    Locale locale,
    String name,
    String note, {
    Size size = const Size(1170, 4200),
  }) async {
    await pump(tester, locale, empty: false, size: size, note: note);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('cart preview English with a special request', (tester) async {
    await notePreview(
      tester,
      const Locale('en'),
      'cart_note_en',
      'No spicy, extra bread please',
    );
  });

  testWidgets('cart preview Arabic with a special request', (tester) async {
    await notePreview(
      tester,
      const Locale('ar'),
      'cart_note_ar',
      'من غير شطة، عيش زيادة',
    );
  });

  testWidgets('cart note preview English tablet', (tester) async {
    await notePreview(
      tester,
      const Locale('en'),
      'cart_note_tablet_en',
      'No spicy, extra bread please',
      size: const Size(2502, 4200),
    );
  });

  testWidgets('cart note preview Arabic tablet', (tester) async {
    await notePreview(
      tester,
      const Locale('ar'),
      'cart_note_tablet_ar',
      'من غير شطة، عيش زيادة',
      size: const Size(2502, 4200),
    );
  });

  Future<void> promoPreview(
    WidgetTester tester,
    Locale locale,
    String name,
    String code, {
    Size size = const Size(1170, 4200),
  }) async {
    await pump(tester, locale, empty: false, size: size, promoCode: code);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('cart preview English with an applied promo', (tester) async {
    await promoPreview(
      tester,
      const Locale('en'),
      'cart_promo_applied_en',
      'JAYLAK20',
    );
  });

  testWidgets('cart preview Arabic with an applied promo', (tester) async {
    await promoPreview(
      tester,
      const Locale('ar'),
      'cart_promo_applied_ar',
      'JAYLAK20',
    );
  });

  testWidgets('cart preview English with an invalid promo', (tester) async {
    await promoPreview(
      tester,
      const Locale('en'),
      'cart_promo_invalid_en',
      'NOPE',
    );
  });

  testWidgets('cart preview Arabic with an invalid promo', (tester) async {
    await promoPreview(
      tester,
      const Locale('ar'),
      'cart_promo_invalid_ar',
      'NOPE',
    );
  });

  testWidgets('cart preview English tablet with an applied promo', (
    tester,
  ) async {
    await promoPreview(
      tester,
      const Locale('en'),
      'cart_promo_applied_tablet_en',
      'JAYLAK20',
      size: const Size(2502, 4200),
    );
  });

  testWidgets('cart preview Arabic tablet with an applied promo', (
    tester,
  ) async {
    await promoPreview(
      tester,
      const Locale('ar'),
      'cart_promo_applied_tablet_ar',
      'JAYLAK20',
      size: const Size(2502, 4200),
    );
  });

  testWidgets('cart preview English tablet with an invalid promo', (
    tester,
  ) async {
    await promoPreview(
      tester,
      const Locale('en'),
      'cart_promo_invalid_tablet_en',
      'NOPE',
      size: const Size(2502, 4200),
    );
  });

  testWidgets('cart preview Arabic tablet with an invalid promo', (
    tester,
  ) async {
    await promoPreview(
      tester,
      const Locale('ar'),
      'cart_promo_invalid_tablet_ar',
      'NOPE',
      size: const Size(2502, 4200),
    );
  });

  testWidgets('cart empty preview English', (tester) async {
    await emptyPreview(tester, const Locale('en'), 'cart_empty_en');
  });

  testWidgets('cart empty preview Arabic', (tester) async {
    await emptyPreview(tester, const Locale('ar'), 'cart_empty_ar');
  });

  testWidgets('cart preview English tablet', (tester) async {
    await preview(
      tester,
      const Locale('en'),
      'cart_tablet_en',
      size: const Size(2502, 4200),
    );
  });

  testWidgets('cart preview Arabic tablet', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'cart_tablet_ar',
      size: const Size(2502, 4200),
    );
  });

  testWidgets('cart empty preview English tablet', (tester) async {
    await emptyPreview(
      tester,
      const Locale('en'),
      'cart_empty_tablet_en',
      size: const Size(2502, 2532),
    );
  });

  testWidgets('cart empty preview Arabic tablet', (tester) async {
    await emptyPreview(
      tester,
      const Locale('ar'),
      'cart_empty_tablet_ar',
      size: const Size(2502, 2532),
    );
  });
}
