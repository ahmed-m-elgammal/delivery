// A quote priced for the cart as it was must not strip a line the customer
// added while it was in flight.
//
// The reader applies a quote's per-line prices to the cart and drops the lines
// the quote did not price. When a change queues a second read, the answer for
// the older cart is discarded rather than applied, so the added line is still
// there when the queued read prices the cart as it now stands.
import 'dart:async';

import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

const _vendor = Vendor(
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

const _falafel = Product(
  id: 'p2',
  nameEn: 'Falafel',
  nameAr: 'طعمية',
  sectionId: 's1',
  pricePiasters: 5000,
  descriptionEn: '',
  descriptionAr: '',
);

/// Prices only the lines it is asked about, and waits to be released.
class _GatedQuote implements CartQuoteSource {
  final _gate = Completer<void>();
  int calls = 0;

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async {
    calls++;
    final asked = [for (final line in lines) line];
    await _gate.future;
    var items = 0;
    final quoted = <CartQuoteLine>[];
    for (final line in asked) {
      final unit = line.variantId == 'p1' ? 9500 : 5000;
      items += unit * line.quantity;
      quoted.add(
        CartQuoteLine(
          variantId: line.variantId,
          unitPricePiasters: unit,
          lineTotalPiasters: unit * line.quantity,
          quantity: line.quantity,
          optionIds: line.optionIds,
        ),
      );
    }
    return CartQuote(
      itemsTotalPiasters: items,
      deliveryFeePiasters: 2500,
      totalPiasters: items + 2500,
      mode: 'flat',
      lines: quoted,
    );
  }
}

List<String> _ids(CartRepository cart) => [
  for (final part in cart.parts.value)
    for (final line in part.lines) line.product.id,
];

void main() {
  test('a line added while a quote is in flight is not dropped', () async {
    final cart = InMemoryCartRepository(
      seed: [
        CartVendorPart(
          vendor: _vendor,
          lines: const [CartLine(product: _shawarma, quantity: 1)],
        ),
      ],
    );
    final quote = _GatedQuote();
    final vm = CartViewModel(
      cartRepository: cart,
      promoRepository: FakePromoRepository(),
      ordersRepository: InMemoryOrdersRepository(),
      quoteSource: quote,
    );
    await Future<void>.delayed(Duration.zero);
    expect(quote.calls, 1);

    // the customer adds a second item while the quote for one line is out
    cart.addItem(_vendor, _falafel);
    expect(_ids(cart), ['p1', 'p2']);

    quote.release();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(_ids(cart), ['p1', 'p2'], reason: 'the added line must survive');
    vm.dispose();
  });

  test('emptying the cart mid-quote leaves no read in flight', () async {
    // the discard means the answer in flight never completes the read, and the
    // queued read is the empty-cart branch: if neither clears `reading`, the
    // screen keeps Place order disabled forever
    final cart = InMemoryCartRepository(
      seed: [
        CartVendorPart(
          vendor: _vendor,
          lines: const [CartLine(product: _shawarma, quantity: 1)],
        ),
      ],
    );
    final quote = _GatedQuote();
    final vm = CartViewModel(
      cartRepository: cart,
      promoRepository: FakePromoRepository(),
      ordersRepository: InMemoryOrdersRepository(),
      quoteSource: quote,
    );
    await Future<void>.delayed(Duration.zero);
    expect(quote.calls, 1);

    cart.clear();
    quote.release();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(vm.quoteReading, isFalse, reason: 'the read must not stay in flight');
    expect(_ids(cart), isEmpty);
    vm.dispose();
  });
}
