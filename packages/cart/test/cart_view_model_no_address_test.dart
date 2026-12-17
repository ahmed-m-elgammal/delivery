import 'package:cart/cart.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cart_quote_fake.dart';

import 'package:orders/orders.dart';
import 'package:promo/promo_testing.dart';

/// Orders seam that refuses placement the way a customer with no stored
/// address is refused.
class _NoAddressOrdersRepository implements OrdersRepository {
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  @override
  ValueListenable<int> get revision => _revision;

  @override
  Future<OrdersData> fetchOrders() =>
      throw UnimplementedError('placement tests never fetch');

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw const OrderFailure(OrderFailure.noAddress);

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() =>
      throw UnimplementedError('placement tests never track');

  @override
  Future<void> cancelOrder() =>
      throw UnimplementedError('placement tests never cancel');
}

void main() {
  group('CartViewModel no address', () {
    test('no address is its own state, so the view offers the address '
        'screen instead of a dead end', () async {
      final cart = InMemoryCartRepository.fixture();
      final vm = CartViewModel(
        cartRepository: cart,
        promoRepository: const FakePromoRepository(),
        ordersRepository: _NoAddressOrdersRepository(),
        quoteSource: FixtureQuoteSource(cart),
      );
      await pumpEventQueue();
      addTearDown(vm.dispose);

      await vm.placeOrder();

      expect(vm.placementFailed, isTrue);
      expect(vm.placementFailureCode, OrderFailure.noAddress);
      expect(vm.needsAddress, isTrue);
    });
  });
}
