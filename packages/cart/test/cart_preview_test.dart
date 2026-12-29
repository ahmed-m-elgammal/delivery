import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// Full-content previews of the cart screen in both languages (phone
/// width, taller than a phone so the whole scrolled page is visible),
/// compared against docs/wireframes/3-checkout.png before capture.
/// These PNGs are the screenshots sent to Ali for review
/// (screen-per-PR rule, Telegram 52201666), so they must render real
/// fonts and the real brand theme. The empty-state previews ship with
/// the screen (Ali 52390653).
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    // tablet previews pass 2502 px wide (834 logical, Ali 52780749)
    Size size = const Size(1170, 4200),
  }) async {
    // taller than a phone so address card, map, items, fees, promo,
    // payment and the place-order button all fit one capture
    await pumpCart(
      tester,
      locale,
      empty: false,
      size: size,
      // the dashboard's support number, so the preview shows the Call and
      // WhatsApp row a configured build draws
    );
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
    await pumpCart(tester, locale, empty: true, size: size);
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
    await pumpCart(tester, locale, empty: false, size: size, note: note);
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
    await pumpCart(tester, locale, empty: false, size: size, promoCode: code);
    // the code lives on the confirm step
    await walkToPayment(tester, locale);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('a rejected promo code is announced, not only shown', (
    tester,
  ) async {
    final said = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        if (message is Map && message['type'] == 'announce') {
          said.add((message['data'] as Map)['message'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<
        Object?
      >(SystemChannels.accessibility, null),
    );
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
      promoCode: 'BADCODE',
    );
    // the code lives on the confirm step, so the announcement is made there
    await walkToPayment(tester, const Locale('en'));
    // the message lives inside the field's decoration and the customer is on
    // Apply, so nothing moves focus to it
    // the fake backend refuses an unknown code the way the real one does, so
    // the announcement carries the reason the customer can act on
    expect(said, contains("That code doesn't exist. Check it and try again."));
  });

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
