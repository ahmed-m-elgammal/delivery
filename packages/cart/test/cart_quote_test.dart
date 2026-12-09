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
    expect(vm.deliveryPiasters, 3800);
    expect(vm.totalPiasters, vm.itemsSubtotalPiasters + 3800);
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

  test('a quote that fails leaves the card fee standing', () async {
    final source = _Quote(null);
    final vm = _viewModel(source);
    await pumpEventQueue();

    expect(vm.quoteReading, isFalse);
    expect(vm.deliveryPiasters, 1500);
    vm.dispose();
  });

  test('a build with no quote source prices nothing and orders at once', () async {
    final orders = _CountingOrders();
    final vm = CartViewModel(
      cartRepository: InMemoryCartRepository.fixture(),
      promoRepository: const FakePromoRepository(),
      ordersRepository: orders,
    );

    expect(vm.quoteReading, isFalse);
    expect(vm.deliveryPiasters, 1500);
    await vm.placeOrder();
    expect(orders.placements, 1);
    vm.dispose();
  });
}
