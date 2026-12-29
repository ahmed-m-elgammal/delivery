import 'package:cart/cart.dart';
import 'package:orders/orders.dart';
import 'package:cart/src/presentation/checkout_failure_text.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// One saved address, so the checkout's address step can be left: the refusal
/// line is drawn above the confirm, on the last step.
class _Book implements AddressBook {
  @override
  Future<List<CustomerAddress>> addresses() async => const [
    CustomerAddress(id: 'a1', line: '12 Nile St, Giza', phone: '01000000001'),
  ];
}

/// The checkout refusal map: the backend's own code, said in the customer's
/// language. vendor_busy is the first code beyond the two special cases, so it
/// is the one that proves an unknown code falls back instead of leaking prose.
void main() {
  setUpAll(loadBrandFonts);

  Future<CartLocalizations> load(String code) =>
      CartLocalizations.delegate.load(Locale(code));

  group('checkoutFailureText', () {
    test('one_home_kitchen is said the same way from the quote and from '
        'placement', () async {
      final en = await load('en');
      final ar = await load('ar');
      for (final code in [
        'place_order:one_home_kitchen',
        'quote_cart:one_home_kitchen',
      ]) {
        expect(
          checkoutFailureText(en, code: code, needsAddress: false),
          en.orderErrorOneHomeKitchen,
        );
        expect(
          checkoutFailureText(ar, code: code, needsAddress: false),
          ar.orderErrorOneHomeKitchen,
        );
      }
      expect(en.orderErrorOneHomeKitchen, isNot(en.orderPlaceFailed));
      expect(ar.orderErrorOneHomeKitchen, isNot(ar.orderPlaceFailed));
    });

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
            code: 'place_order:an_unknown_code',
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

    test('every permanent refusal code says its own line, in both '
        'languages', () async {
      final en = await load('en');
      final ar = await load('ar');
      const codes = [
        'place_order:vendor_closed',
        'place_order:vendor_unavailable',
        'place_order:item_unavailable',
        'place_order:item_not_found',
        'place_order:weight_item_not_supported',
        'place_order:outstanding_debt',
        'place_order:blocked',
        'place_order:too_many_vendors',
        'place_order:mixed_delivery_modes',
        'place_order:not_signed_in',
      ];
      final linesEn = <String>{};
      for (final code in codes) {
        final lineEn = checkoutFailureText(en, code: code, needsAddress: false);
        final lineAr = checkoutFailureText(ar, code: code, needsAddress: false);
        expect(lineEn, isNot(en.orderPlaceFailed), reason: code);
        expect(lineAr, isNot(ar.orderPlaceFailed), reason: code);
        expect(lineEn, isNot(en.orderErrorVendorBusy), reason: code);
        expect(linesEn.add(lineEn), isTrue, reason: '\$code repeats a line');
      }
    });

    test('each of the six placement refusals says its own sentence, in both '
        'languages', () async {
      final en = await load('en');
      final ar = await load('ar');
      // the codes 0232 and the checkout rebuild touch: profile, fulfilment,
      // lines, the note, the key and pickup. Each one has its own sentence, so
      // a customer is never handed the generic line for a refusal the app can
      // name.
      final expected = <String, (String, String)>{
        'place_order:profile_incomplete': (
          en.orderErrorProfileIncomplete,
          ar.orderErrorProfileIncomplete,
        ),
        'place_order:invalid_fulfilment': (
          en.orderErrorInvalidFulfilment,
          ar.orderErrorInvalidFulfilment,
        ),
        'place_order:invalid_lines': (
          en.orderErrorInvalidLines,
          ar.orderErrorInvalidLines,
        ),
        'place_order:note_too_long': (
          en.orderErrorNoteTooLong,
          ar.orderErrorNoteTooLong,
        ),
        'place_order:invalid_idempotency_key': (
          en.orderErrorInvalidIdempotencyKey,
          ar.orderErrorInvalidIdempotencyKey,
        ),
        'place_order:pickup_one_vendor': (
          en.orderErrorPickupOneVendor,
          ar.orderErrorPickupOneVendor,
        ),
      };
      final lines = <String>{};
      for (final entry in expected.entries) {
        final lineEn = checkoutFailureText(
          en,
          code: entry.key,
          needsAddress: false,
        );
        final lineAr = checkoutFailureText(
          ar,
          code: entry.key,
          needsAddress: false,
        );
        expect(lineEn, entry.value.$1, reason: entry.key);
        expect(lineAr, entry.value.$2, reason: entry.key);
        expect(lineEn, isNot(en.orderPlaceFailed), reason: entry.key);
        expect(lineAr, isNot(ar.orderPlaceFailed), reason: entry.key);
        expect(lines.add(lineEn), isTrue, reason: '${entry.key} repeats a line');
      }
    });

    test('a promo refusal says the code was the problem, in both '
        'languages', () async {
      final en = await load('en');
      final ar = await load('ar');
      const codes = [
        'place_order:promo_already_used',
        'place_order:promo_not_found',
        'place_order:promo_exhausted',
        'place_order:promo_not_in_period',
        'place_order:promo_already_applied',
      ];
      for (final code in codes) {
        final lineEn = checkoutFailureText(en, code: code, needsAddress: false);
        final lineAr = checkoutFailureText(ar, code: code, needsAddress: false);
        expect(lineEn, isNot(en.orderPlaceFailed), reason: code);
        expect(lineEn, isNot(en.promoErrorInvalid), reason: code);
        expect(lineAr, isNot(ar.orderPlaceFailed), reason: code);
        expect(lineAr, isNot(ar.promoErrorInvalid), reason: code);
      }
      // a promo code the map has no line for still reads as a promo problem
      expect(
        checkoutFailureText(
          en,
          code: 'place_order:promo_something_new',
          needsAddress: false,
        ),
        en.promoErrorInvalid,
      );
    });

    test('a promo refusal is the one that clears the applied code', () {
      expect(
        checkoutFailureClearsPromo('place_order:promo_already_used'),
        isTrue,
      );
      expect(checkoutFailureClearsPromo('place_order:promo_exhausted'), isTrue);
      expect(checkoutFailureClearsPromo('place_order:vendor_closed'), isFalse);
      expect(
        checkoutFailureClearsPromo('place_order:item_unavailable'),
        isFalse,
      );
      expect(checkoutFailureClearsPromo(null), isFalse);
    });

    test('only a refusal about the menu re-reads it', () {
      expect(checkoutFailureMovesMenu('place_order:item_unavailable'), isTrue);
      expect(checkoutFailureMovesMenu('place_order:item_not_found'), isTrue);
      expect(
        checkoutFailureMovesMenu('place_order:weight_item_not_supported'),
        isTrue,
      );
      expect(checkoutFailureMovesMenu('place_order:vendor_closed'), isFalse);
      expect(checkoutFailureMovesMenu('place_order:outstanding_debt'), isFalse);
      expect(checkoutFailureMovesMenu(null), isFalse);
    });

    test(
      'an address with no map point says what to do, in both languages',
      () async {
        final en = await load('en');
        final ar = await load('ar');
        // place_order refuses the address alone, so its line names the
        // address; the quote's code covers the address OR the shop's branch
        // (0359), so it keeps the line that names both
        expect(
          checkoutFailureText(
            en,
            code: 'place_order:address_no_location',
            needsAddress: false,
          ),
          en.orderErrorAddressNoPoint,
        );
        expect(
          checkoutFailureText(
            ar,
            code: 'place_order:address_no_location',
            needsAddress: false,
          ),
          ar.orderErrorAddressNoPoint,
        );
        expect(
          checkoutFailureText(
            en,
            code: 'quote_cart:no_location',
            needsAddress: false,
          ),
          en.quoteErrorNoPoint,
        );
        expect(
          checkoutFailureText(
            ar,
            code: 'quote_cart:no_location',
            needsAddress: false,
          ),
          ar.quoteErrorNoPoint,
        );
        expect(
          en.orderErrorAddressNoPoint,
          isNot(en.orderPlaceFailed),
          reason: 'the customer is told which way out, not that it failed',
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

  testWidgets('an already-applied promo refusal shows its own line', (
    tester,
  ) async {
    final en = await load('en');
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      addressBook: _Book(),
      failureCode: 'place_order:promo_already_applied',
    );
    await walkToPayment(tester, const Locale('en'));
    expect(find.text(en.promoErrorAlreadyApplied), findsOneWidget);
    expect(find.text(en.promoErrorInvalid), findsNothing);
    expect(find.text(en.orderPlaceFailed), findsNothing);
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
      addressBook: _Book(),
      failureCode: 'place_order:vendor_busy',
    );
    await walkToPayment(tester, const Locale('en'));
    expect(find.text(en.orderErrorVendorBusy), findsOneWidget);
    expect(find.text(en.orderPlaceFailed), findsNothing);
  });

  testWidgets('an item_unavailable refusal shows its line on the cart', (
    tester,
  ) async {
    final en = await load('en');
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 4200),
      place: true,
      addressBook: _Book(),
      failureCode: 'place_order:item_unavailable',
    );
    await walkToPayment(tester, const Locale('en'));
    expect(find.text(en.orderErrorItemUnavailable), findsOneWidget);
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
      addressBook: _Book(),
      failureCode: 'place_order:vendor_busy',
    );
    await walkToPayment(tester, const Locale('ar'));
    expect(find.text(ar.orderErrorVendorBusy), findsOneWidget);
  });
}
