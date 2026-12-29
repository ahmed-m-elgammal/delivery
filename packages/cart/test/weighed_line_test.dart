import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:cart/src/presentation/checkout_failure_text.dart';
import 'package:cart/src/presentation/quote_failure_text.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

/// A weighed line from the cart to the server, and the three things the server
/// can say about one it cannot price (0369-0372).
///
/// The cart is the only place that knows which amount the customer picked, and
/// the server prices from that id and nothing else: it never receives grams and
/// never receives a price. So the payload is the contract, and it is asserted
/// here rather than left to the screens.
void main() {
  group('a weighed line on the wire', () {
    test('carries the amount the customer picked', () {
      const line = OrderLine(
        variantId: 'v-rice',
        quantity: 1,
        weightOptionId: 'w-500',
      );
      final json = line.toJson();
      expect(json['weight_option_id'], 'w-500');
      expect(json.containsKey('grams'), isFalse,
          reason: 'the server reads grams from the shop row, not from a phone');
      expect(json.containsKey('price'), isFalse);
    });

    test('a plain line sends no amount at all', () {
      const line = OrderLine(variantId: 'v-tea', quantity: 2);
      expect(line.toJson().containsKey('weight_option_id'), isFalse);
    });

    test('two amounts of one item are two lines', () {
      final half = CartLine(
        product: _rice,
        quantity: 1,
        weightOption: const WeightOption(id: 'w-500', grams: 500),
      );
      final kilo = CartLine(
        product: _rice,
        quantity: 1,
        weightOption: const WeightOption(id: 'w-1000', grams: 1000),
      );
      expect(half.key, isNot(kilo.key));
      expect(half.key, contains('w-500'));
    });

    test('the line shows the amount it is for', () {
      final line = CartLine(
        product: _rice,
        quantity: 1,
        serverUnitPricePiasters: 2250,
        weightOption: const WeightOption(id: 'w-500', grams: 500),
      );
      expect(line.weightOption?.grams, 500);
      expect(line.totalPiasters, 2250,
          reason: 'the money is the server price for that amount');
    });
  });

  group('the cart says why a weighed line cannot be priced', () {
    late CartLocalizations en;
    late CartLocalizations ar;
    setUpAll(() async {
      en = await CartLocalizations.delegate.load(const Locale('en'));
      ar = await CartLocalizations.delegate.load(const Locale('ar'));
    });

    const codes = [
      'weight_amount_required',
      'weight_amount_invalid',
      'weight_price_missing',
    ];

    test('each quote code has its own sentence, in both languages', () {
      for (final code in codes) {
        final said = quoteFailureText(en, code: 'quote_cart:$code');
        expect(said, isNot(en.quoteRefusedUnknown),
            reason: 'a known reason is not answered as an unknown one');
        expect(said.trim(), isNotEmpty);
        final inArabic = quoteFailureText(ar, code: 'quote_cart:$code');
        expect(inArabic, isNot(ar.quoteRefusedUnknown));
        expect(inArabic, isNot(said), reason: 'Arabic is its own sentence');
      }
      // three reasons, three different sentences: a customer who picked no
      // amount and a shop with no kilo price are not the same problem
      final sentences = {
        for (final code in codes) quoteFailureText(en, code: 'quote_cart:$code'),
      };
      expect(sentences, hasLength(3));
    });

    test('the same three from placement', () {
      for (final code in codes) {
        final said = checkoutFailureText(
          en,
          code: 'place_order:$code',
          needsAddress: false,
        );
        expect(said, isNot(en.orderPlaceFailed));
        expect(
          checkoutFailureText(ar, code: 'place_order:$code', needsAddress: false),
          isNot(ar.orderPlaceFailed),
        );
      }
    });

    test('a weighed refusal does not send the customer back to the menu', () {
      // the menu did not move: the cart's own line is what is wrong, so the
      // checkout must not silently re-read and rebuild the cart
      for (final code in codes) {
        expect(checkoutFailureMovesMenu('place_order:$code'), isFalse);
      }
    });
  });
}

const _rice = Product(
  id: 'v-rice',
  nameEn: 'Rice',
  nameAr: 'رز',
  sectionId: 's1',
  pricePiasters: 4500,
  descriptionEn: '',
  descriptionAr: '',
  soldByWeight: true,
  pricePerKgPiasters: 4500,
);
