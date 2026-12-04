import 'package:cart/cart.dart';
import 'package:cart/src/presentation/checkout_failure_text.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The checkout refusal map: the backend's own code, said in the customer's
/// language. vendor_busy is the first code beyond the two special cases, so it
/// is the one that proves an unknown code falls back instead of leaking prose.
void main() {
  setUpAll(loadBrandFonts);

  Future<CartLocalizations> load(String code) =>
      CartLocalizations.delegate.load(Locale(code));

  group('checkoutFailureText', () {
    test('vendor_busy says the vendor is busy, in both languages', () async {
      final en = await load('en');
      final ar = await load('ar');
      expect(
        checkoutFailureText(
          en,
          code: 'place_order:vendor_busy',
          needsAddress: false,
        ),
        en.orderErrorVendorBusy,
      );
      expect(
        checkoutFailureText(
          ar,
          code: 'place_order:vendor_busy',
          needsAddress: false,
        ),
        ar.orderErrorVendorBusy,
      );
      expect(en.orderErrorVendorBusy, isNot(en.orderPlaceFailed));
      expect(ar.orderErrorVendorBusy, isNot(ar.orderPlaceFailed));
    });

    test(
      'a code the map does not know falls back to the generic line',
      () async {
        final en = await load('en');
        expect(
          checkoutFailureText(
            en,
            code: 'place_order:vendor_closed',
            needsAddress: false,
          ),
          en.orderPlaceFailed,
        );
      },
    );

    test(
      'a failure that never reached the server is the generic line',
      () async {
        final en = await load('en');
        expect(
          checkoutFailureText(en, code: null, needsAddress: false),
          en.orderPlaceFailed,
        );
      },
    );

    test('a missing address keeps its own line', () async {
      final en = await load('en');
      expect(
        checkoutFailureText(
          en,
          code: 'place_order:no_address',
          needsAddress: true,
        ),
        en.addressNeedOne,
      );
    });
  });

  testWidgets('a vendor_busy refusal shows its line on the cart', (
    tester,
  ) async {
    final en = await load('en');
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      failureCode: 'place_order:vendor_busy',
    );
    expect(find.text(en.orderErrorVendorBusy), findsOneWidget);
    expect(find.text(en.orderPlaceFailed), findsNothing);
  });

  testWidgets('a vendor_busy refusal shows its Arabic line on the cart', (
    tester,
  ) async {
    final ar = await load('ar');
    await pumpCart(
      tester,
      const Locale('ar'),
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      failureCode: 'place_order:vendor_busy',
    );
    expect(find.text(ar.orderErrorVendorBusy), findsOneWidget);
  });
}
