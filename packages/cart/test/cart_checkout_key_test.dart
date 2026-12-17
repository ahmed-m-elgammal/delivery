import 'package:cart/cart.dart';
import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

import 'cart_quote_fake.dart';

/// One key per checkout attempt (0108). A retry of the same attempt has to
/// carry the same key, or the server places a second order; a new attempt has
/// to carry a new one, or a customer who really is ordering twice gets the
/// first order back.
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

const _falafel = Product(
  id: 'p2',
  nameEn: 'Falafel',
  nameAr: 'طعمية',
  sectionId: 's1',
  pricePiasters: 5000,
  descriptionEn: '',
  descriptionAr: '',
);

/// Records the key every placement carries, and can refuse one attempt the way
/// the server refuses a checkout.
class _KeyedOrders extends InMemoryOrdersRepository {
  final List<String?> keys = [];
  int failures = 0;

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) {
    keys.add(order.idempotencyKey);
    if (failures > 0) {
      failures--;
      throw const OrderFailure('place_order:vendor_closed');
    }
    return super.placeOrder(order);
  }
}

InMemoryCartRepository _cart() => InMemoryCartRepository(
  seed: const [
    CartVendorPart(
      vendor: _kitchen,
      lines: [CartLine(product: _shawarma, quantity: 1)],
    ),
  ],
);

CartViewModel _viewModel(InMemoryCartRepository cart, _KeyedOrders orders) =>
    CartViewModel(
      cartRepository: cart,
      promoRepository: const FakePromoRepository(),
      ordersRepository: orders,
      quoteSource: FixtureQuoteSource(cart),
    );

void main() {
  test('a retry after a refused checkout carries the same key', () async {
    final cart = _cart();
    final orders = _KeyedOrders()..failures = 1;
    final vm = _viewModel(cart, orders);
    await pumpEventQueue();

    await vm.placeOrder();
    expect(vm.placementFailed, isTrue);

    // the customer taps again: the same checkout attempt, so the same key
    await vm.placeOrder();
    expect(orders.keys.length, 2);
    expect(orders.keys.first, isNotNull);
    expect(orders.keys[1], orders.keys.first);
    vm.dispose();
  });

  test('a checkout after a successful one starts a new key', () async {
    final cart = _cart();
    final firstOrders = _KeyedOrders();
    final first = _viewModel(cart, firstOrders);
    await pumpEventQueue();
    await first.placeOrder();
    final firstKey = firstOrders.keys.single;
    first.dispose();

    // the success cleared the cart; the customer shops again and checks out
    cart.addItem(_kitchen, _shawarma);
    final secondOrders = _KeyedOrders();
    final second = _viewModel(cart, secondOrders);
    await pumpEventQueue();
    await second.placeOrder();
    expect(secondOrders.keys.single, isNotNull);
    expect(secondOrders.keys.single, isNot(firstKey));
    second.dispose();
  });

  test('editing the cart after a refused checkout starts a new key', () async {
    final cart = _cart();
    final orders = _KeyedOrders()..failures = 1;
    final vm = _viewModel(cart, orders);
    await pumpEventQueue();

    await vm.placeOrder();
    expect(vm.placementFailed, isTrue);
    final refusedKey = orders.keys.single;

    // what is being bought changed, so this is no longer the same attempt: a
    // retry must not be answered with an order for the cart as it was
    cart.addItem(_kitchen, _falafel);
    await pumpEventQueue();
    await vm.placeOrder();
    expect(orders.keys.length, 2);
    expect(orders.keys[1], isNotNull);
    expect(orders.keys[1], isNot(refusedKey));
    vm.dispose();
  });
}
