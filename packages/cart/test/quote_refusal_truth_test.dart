import 'dart:ui' show Locale, Size;

import 'package:cart/src/presentation/quote_failure_text.dart';
import 'package:cart/l10n/cart_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

import 'cart_test_pump.dart';

/// The blind tester's first three findings on the quote's sentences: two of them
/// claimed something that had not happened, and one blamed the customer for the
/// shop's own missing pin.
///
/// The sentences have to be true at the moment they are shown, because the
/// customer acts on them.
class _RefusingQuote implements CartQuoteSource {
  _RefusingQuote(this.code);

  final String code;

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async => throw OrderFailure(code);
}

void main() {
  setUpAll(loadBrandFonts);

  late CartLocalizations en;
  late CartLocalizations ar;
  setUp(() async {
    en = await CartLocalizations.delegate.load(const Locale('en'));
    ar = await CartLocalizations.delegate.load(const Locale('ar'));
  });

  group('the cart does not claim it changed what it left alone', () {
    test('an item that cannot be sold: no claim that the cart moved', () {
      final text = quoteFailureText(en, code: 'quote_cart:item_unavailable');

      // the reader keeps the cart as it is on a refusal: nothing was updated
      expect(text, isNot(contains('updated your cart')));
      expect(
        text,
        'One of the items in your cart can\'t be ordered right now. Check the '
        'items and try again.',
      );
    });

    test('a cart the server cannot read: no claim that an order was placed', () {
      final text = quoteFailureText(en, code: 'quote_cart:invalid_lines');

      expect(text, isNot(contains('place the order again')));
      expect(
        text,
        'Something in your cart couldn\'t be read. Check the items and try '
        'again.',
      );
    });
  });

  group('a missing map point is not always the customer\'s', () {
    test('the distance cannot be worked out, and the line names both sides', () {
      final text = quoteFailureText(en, code: 'quote_cart:no_location');

      // 0359 raises this for the address OR the shop's branch, and the server
      // does not say which, so the sentence must not tell the customer to go
      // and pick a point they may already have picked
      expect(text, isNot(contains('Pick a point on the map')));
      expect(
        text,
        'We can\'t work out the distance for this order: the address or the '
        'shop has no map point. Try another address, or try again later.',
      );
    });
  });

  group('signed out is said one way', () {
    test('the Arabic quote line has the shape the rest of the app uses', () {
      expect(
        quoteFailureText(ar, code: 'quote_cart:not_signed_in'),
        'سجّل دخول تاني عشان نقدر نحسب طلبك.',
      );
    });
  });

  testWidgets('the item line the customer reads on the card is the new one', (
    tester,
  ) async {
    await pumpCart(
      tester,
      const Locale('en'),
      empty: false,
      size: const Size(1170, 2532),
      quoteSource: _RefusingQuote('quote_cart:item_unavailable'),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'One of the items in your cart can\'t be ordered right now. Check the '
        'items and try again.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('We updated your cart'), findsNothing);
  });
}
