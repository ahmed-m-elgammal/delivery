import 'dart:convert';

import 'package:cart/src/presentation/cart_quote_reader.dart';
import 'package:catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

import 'support/cart_quote_payload.dart';

/// `CartQuoteReader` against what `quote_cart()` really answers.
///
/// The cart shows the server's fee, never its own arithmetic (0079). The body
/// in `support/cart_quote_payload.dart` is the function's answer for a cart of
/// two vendors in flat mode: 14000 of food and a 3125 fee, which is the 2500
/// base plus the 25 percent the second vendor adds. A renamed field or a
/// changed unit has to fail here.
class _Server implements CartQuoteSource {
  _Server(this.payload);

  final String payload;
  int calls = 0;

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async {
    calls++;
    return CartQuote.fromJson(jsonDecode(payload) as Map<String, dynamic>);
  }
}

const _kitchen = Vendor(
  id: 'v1',
  nameEn: 'Demo Kitchen',
  nameAr: 'ديمو كيتشن',
  typeEn: 'Restaurant',
  typeAr: 'مطعم',
  etaMinMinutes: 20,
  etaMaxMinutes: 30,
  deliveryFeePiasters: 2500,
  status: VendorStatus.open,
  hoursLineEn: 'Open now',
  hoursLineAr: 'مفتوح دلوقتي',
  categoriesEn: ['Grills'],
  categoriesAr: ['مشويات'],
  fleet: DeliveryFleet.marketak,
);

const _shawarma = Product(
  id: 'p1',
  nameEn: 'Shawarma',
  nameAr: 'شاورما',
  sectionId: 's1',
  pricePiasters: 9500,
  descriptionEn: '',
  descriptionAr: '',
);

const _cart = [
  CartVendorPart(
    vendor: _kitchen,
    lines: [CartLine(product: _shawarma, quantity: 2)],
  ),
];

void main() {
  late int changed;
  setUp(() => changed = 0);

  CartQuoteReader reader(CartQuoteSource? source) =>
      CartQuoteReader(source: source, onChanged: () => changed++);

  test('the fee and the total on screen are the server figures', () async {
    final server = _Server(cartQuotePayload);
    final quote = reader(server);

    await quote.read(_cart, Fulfilment.delivery);

    expect(server.calls, 1);
    expect(quote.reading, isFalse);
    // 3125 piasters: the base plus the extra vendor's share
    expect(quote.feePiasters, 3125);
    // 14000 of food plus that fee
    expect(quote.totalPiasters, 17125);
    expect(quote.outOfRange, isFalse);
    expect(changed, greaterThan(0), reason: 'the screen is told to redraw');
  });

  test(
    'an emptied cart drops the quote instead of keeping a stale fee',
    () async {
      final quote = reader(_Server(cartQuotePayload));
      await quote.read(_cart, Fulfilment.delivery);
      expect(quote.feePiasters, 3125);

      await quote.read(const [], Fulfilment.delivery);

      expect(quote.feePiasters, isNull);
      expect(quote.totalPiasters, isNull);
    },
  );

  test('a body without the fields the cart reads is a zero fee, which is why '
      'the recorded quote is pinned', () async {
    // CartQuote.fromJson falls back to 0 for a missing field, so a renamed
    // column does not fail loudly on this side: it prices the delivery at
    // nothing. The test above is the guard, and it only holds while its body
    // is the function's real answer.
    final quote = reader(_Server('{"error":"quote_cart:item_unavailable"}'));
    await quote.read(_cart, Fulfilment.delivery);
    expect(quote.reading, isFalse);
    expect(quote.feePiasters, 0);
    expect(quote.totalPiasters, 0);
  });

  test('a build with no backend prices nothing', () async {
    final quote = reader(null);
    await quote.read(_cart, Fulfilment.delivery);
    expect(quote.reading, isFalse);
    expect(quote.feePiasters, isNull);
    expect(changed, 0);
  });
}
