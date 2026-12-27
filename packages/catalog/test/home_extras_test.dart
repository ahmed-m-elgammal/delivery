import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// The four home fields that used to be constants in the live repository
/// (promos, the cart badge, the active order and the last order). Three of them
/// are wired now; the test also pins the fourth, so a future change cannot make
/// the promo row silently reappear or disappear without a read behind it.

/// Orders with a marker only this fake sends, so the test can tell the orders
/// module's data from the home read's own fixture.
class MarkedOrders implements OrdersRepository {
  const MarkedOrders();

  static const marker = 'LIVE-9';

  @override
  Future<OrdersData> fetchOrders() async => OrdersData(
    activeOrder: const ActiveOrderSummary(
      displayId: marker,
      statusCode: 'on_the_way',
      vendorCount: 1,
      itemCount: 1,
      payment: PaymentMethod.cashOnDelivery,
      totalPiasters: 100,
    ),
    pastOrders: [
      PastOrderSummary(
        vendorNameEn: 'Marked Shop',
        vendorNameAr: 'متجر',
        date: DateTime(2026, 12, 20),
        itemCount: 1,
        totalPiasters: 100,
      ),
    ],
  );

  @override
  ValueListenable<int> get revision => ValueNotifier<int>(0);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) async =>
      throw StateError('not in this test');

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() async {}
}

/// An orders read the test can hold open, so "before the first frame" and
/// "after the read" are two different states.
class SlowOrders implements OrdersRepository {
  SlowOrders(this._inner);

  final OrdersRepository _inner;
  final Completer<void> gate = Completer<void>();

  @override
  Future<OrdersData> fetchOrders() async {
    await gate.future;
    return _inner.fetchOrders();
  }

  @override
  ValueListenable<int> get revision => _inner.revision;

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      _inner.placeOrder(order);

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() =>
      _inner.fetchActiveOrderTracking();

  @override
  Future<void> cancelOrder() => _inner.cancelOrder();
}

/// An orders read that fails, the way a flaky connection does.
class FailingOrders implements OrdersRepository {
  @override
  Future<OrdersData> fetchOrders() async => throw StateError('offline');

  @override
  ValueListenable<int> get revision => ValueNotifier<int>(0);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) async =>
      throw StateError('offline');

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() async {}
}

HomeViewModel vm({OrdersViewModel? orders, CartRepository? cart}) =>
    HomeViewModel(
      repository: const FakeCatalogRepository(),
      orders: orders,
      cart: cart,
    );

OrdersViewModel ordersOver(OrdersRepository repository) =>
    OrdersViewModel(repository: repository);

void main() {
  test('the vendors draw before the orders are read', () async {
    final slow = SlowOrders(const MarkedOrders());
    final orders = ordersOver(slow);
    final model = vm(orders: orders);
    await model.load();
    // first frame: the home is there, and the order cards are not, because the
    // orders read is still open
    expect(model.data, isNotNull);
    // first frame: the order card is still the home read's own, because the
    // orders read is open, and the last-order card is whatever the home read
    // carried
    expect(model.data!.activeOrder?.displayId, isNot(MarkedOrders.marker));
    expect(model.ordersRead, isFalse);
    slow.gate.complete();
    await Future<void>.delayed(Duration.zero);
    // and when it lands, both cards are the orders module's
    expect(model.data!.activeOrder?.displayId, MarkedOrders.marker);
    expect(model.data!.lastOrder?.vendorNameEn, 'Marked Shop');
    model.dispose();
  });

  test('the last-order card is the newest past order', () async {
    final repository = InMemoryOrdersRepository();
    final model = vm(orders: ordersOver(repository));
    await model.load();
    await Future<void>.delayed(Duration.zero);
    final past = (await repository.fetchOrders()).pastOrders.first;
    expect(model.data!.lastOrder!.vendorNameEn, past.vendorNameEn);
    expect(model.data!.lastOrder!.itemCount, past.itemCount);
    expect(model.data!.lastOrder!.totalPiasters, past.totalPiasters);
    model.dispose();
  });

  test('the cart badge follows the cart, not a home read', () async {
    // the fixture cart starts with two items, so the badge is right on the
    // first frame: it is read off the cart's own state, with no round trip
    final cart = InMemoryCartRepository.fixture();
    final model = vm(cart: cart);
    await model.load();
    expect(model.data!.cartItemCount, 2);
    cart.clear();
    await Future<void>.delayed(Duration.zero);
    expect(model.data!.cartItemCount, 0);
    model.dispose();
  });

  test('a failed orders read leaves the home up and the cards as they were', () async {
    final model = vm(orders: ordersOver(FailingOrders()));
    await model.load();
    final before = model.data!.activeOrder;
    final beforeLast = model.data!.lastOrder;
    // the extras start unawaited at the end of load(); give the failing read
    // its turns before asking what it settled on
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    // the home did not fail, and nothing from the failed read was applied
    expect(model.failed, isFalse);
    expect(model.data, isNotNull);
    expect(identical(model.data!.activeOrder, before), isTrue);
    expect(identical(model.data!.lastOrder, beforeLast), isTrue);
    // the shared view model has no data to give, so the extras do not claim
    // the cards: the home read's own card stays up
    expect(model.ordersRead, isFalse);
    // but the read is over, and the hero must not keep a slot reserved for it:
    // that reservation was the blank gap under the search bar on the offline
    // home, and it stayed there for as long as the phone stayed offline
    expect(model.ordersSettled, isTrue);
    model.dispose();
  });

  test('promos are still the home read only: the promo module has no list', () async {
    // PromoRepository prices a code; it cannot list promos, so the live
    // repository has nothing to fill this from and the row stays empty there.
    // This pins that the view model adds none of its own.
    final model = vm(orders: ordersOver(InMemoryOrdersRepository()));
    await model.load();
    await Future<void>.delayed(Duration.zero);
    final own = await const FakeCatalogRepository().fetchHome();
    expect(model.data!.promos.length, own.promos.length);
    model.dispose();
  });
}
