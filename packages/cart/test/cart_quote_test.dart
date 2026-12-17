import 'dart:async';

import 'package:cart/cart.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

/// The cart shows the fee the server will charge (0079), not the vendor card's
/// from_fee, which is only the whole fee in flat mode. Place order waits for
/// that quote; with no answer the card's fee stands.
class _Quote implements CartQuoteSource {
  _Quote(this.answer);

  CartQuote? answer;
  int calls = 0;
  Completer<void>? gate;

  @override
  Future<CartQuote> quoteCart({
    required List<OrderLine> lines,
    required Fulfilment fulfilment,
    String? addressId,
  }) async {
    calls++;
    final held = gate;
    if (held != null) await held.future;
    final quote = answer;
    if (quote == null) throw StateError('offline');
    return quote;
  }
}

class _CountingOrders extends InMemoryOrdersRepository {
  int placements = 0;

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) {
    placements++;
    return super.placeOrder(order);
  }
}

const _perDistance = CartQuote(
  itemsTotalPiasters: 19000,
  deliveryFeePiasters: 3800,
  totalPiasters: 22800,
  mode: 'per_distance',
);

CartViewModel _viewModel(CartQuoteSource source, {OrdersRepository? orders}) =>
    CartViewModel(
      cartRepository: InMemoryCartRepository.fixture(),
      promoRepository: const FakePromoRepository(),
      ordersRepository: orders ?? InMemoryOrdersRepository(),
      quoteSource: source,
    );

void main() {
  test('the quoted fee replaces the card fee on the cart', () async {
    final source = _Quote(_perDistance);
    final vm = _viewModel(source);
    await pumpEventQueue();

    expect(source.calls, 1);
    expect(vm.quoteReading, isFalse);
    expect(vm.summary.deliveryPiasters, 3800);
    expect(vm.summary.totalPiasters, vm.summary.itemsTotalPiasters! + 3800);
    vm.dispose();
  });

  test('Place order waits while the fee is being priced', () async {
    final source = _Quote(_perDistance)..gate = Completer<void>();
    final orders = _CountingOrders();
    final vm = _viewModel(source, orders: orders);

    expect(vm.quoteReading, isTrue);
    await vm.placeOrder();
    expect(orders.placements, 0);

    source.gate!.complete();
    await pumpEventQueue();
    expect(vm.quoteReading, isFalse);

    await vm.placeOrder();
    expect(orders.placements, 1);
    vm.dispose();
  });

  test('a quote that fails leaves no total, and says so', () async {
    final source = _Quote(null);
    final vm = _viewModel(source);
    await pumpEventQueue();

    expect(vm.quoteReading, isFalse);
    expect(vm.quoteFailed, isTrue);
    // no fallback to the vendor card's fee: the screen shows no number and
    // Place order waits for one the server agreed to
    expect(vm.summary.deliveryPiasters, isNull);
    expect(vm.summary.totalPiasters, isNull);
    vm.dispose();
  });

  test(
    'a build with no quote source prices nothing and places nothing',
    () async {
      final orders = _CountingOrders();
      final vm = CartViewModel(
        cartRepository: InMemoryCartRepository.fixture(),
        promoRepository: const FakePromoRepository(),
        ordersRepository: orders,
      );

      expect(vm.quoteReading, isFalse);
      // no quote, no total: the screen shows no number rather than the vendor
      // card's base fee, which is only the whole fee in flat mode
      expect(vm.summary.deliveryPiasters, isNull);
      expect(vm.summary.totalPiasters, isNull);
      await vm.placeOrder();
      expect(orders.placements, 0);
      vm.dispose();
    },
  );

  test('the quote carries what the server charged for each line, and the cart '
      'shows it', () async {
    final cart = InMemoryCartRepository.fixture();
    final before = cart.parts.value.single.lines.first;
    final source = _Quote(
      CartQuote(
        itemsTotalPiasters: 19000,
        deliveryFeePiasters: 2500,
        totalPiasters: 21500,
        mode: 'flat',
        lines: [
          CartQuoteLine(
            variantId: before.product.id,
            // the menu's add-on moved: the server charges more than the cart
            // was holding
            unitPricePiasters: before.unitPricePiasters + 400,
            lineTotalPiasters:
                (before.unitPricePiasters + 400) * before.quantity,
          ),
          for (final line in cart.parts.value.single.lines.skip(1))
            CartQuoteLine(
              variantId: line.product.id,
              unitPricePiasters: line.unitPricePiasters,
              lineTotalPiasters: line.totalPiasters,
            ),
        ],
      ),
    );
    final vm = CartViewModel(
      cartRepository: cart,
      promoRepository: const FakePromoRepository(),
      ordersRepository: InMemoryOrdersRepository(),
      quoteSource: source,
    );
    await pumpEventQueue();

    expect(
      vm.parts.single.lines.first.unitPricePiasters,
      before.unitPricePiasters + 400,
    );
    // the customer gets the same notice a menu price change gives
    expect(vm.linesChanged, isTrue);
    vm.dispose();
  });

  test('a code is priced again when the delivery fee moves, so the cart still '
      'shows what place_order will charge', () async {
    final source = _Quote(_perDistance);
    final vm = _viewModel(source);
    await pumpEventQueue();
    expect(vm.summary.deliveryPiasters, 3800);

    await vm.applyPromo(FakePromoRepository.deliveryCode);
    await pumpEventQueue();
    // JAYLAK20 takes 20% off the fee the backend was asked about
    expect(vm.summary.discountPiasters, 760);

    // the customer switches to pickup: a collected order has no delivery fee,
    // so a discount off that fee is worth nothing (0045, 0144:112)
    source.answer = const CartQuote(
      itemsTotalPiasters: 19000,
      deliveryFeePiasters: 0,
      totalPiasters: 19000,
      mode: 'flat',
    );
    vm.setFulfilment(Fulfilment.pickup);
    await pumpEventQueue();
    // the re-price is asked for when the quote lands, and the fake prices after
    // AppDuration.medium, so wait for it rather than for one microtask
    for (var i = 0; i < 40 && vm.summary.discountPiasters != 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    expect(vm.summary.deliveryPiasters, 0);
    expect(
      vm.summary.discountPiasters,
      0,
      reason: 'a delivery discount cannot outlive the fee it came off',
    );
    expect(vm.summary.totalPiasters, vm.summary.itemsTotalPiasters);
    vm.dispose();
  });
}
