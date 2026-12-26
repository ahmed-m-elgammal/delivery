import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:cart/cart.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cart_quote_fake.dart';

import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';

/// Placement that needs an address only for a delivery order, the way the
/// backend does: a pickup order has nowhere to be delivered.
class _DeliveryNeedsAddressRepository extends InMemoryOrdersRepository {
  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) {
    if (order.fulfilment == Fulfilment.delivery) {
      throw const OrderFailure(OrderFailure.noAddress);
    }
    return super.placeOrder(order);
  }
}

/// A vendor with no active branch: nothing to collect from (0046).
const _branchlessVendor = Vendor(
  id: 'no-branch',
  nameEn: 'No Branch Cafe',
  nameAr: 'كافيه بلا فرع',
  typeEn: 'Cafe',
  typeAr: 'كافيه',
  etaMinMinutes: 20,
  etaMaxMinutes: 20,
  deliveryFeePiasters: 1000,
  status: VendorStatus.open,
  hoursLineEn: '',
  hoursLineAr: '',
  categoriesEn: [],
  categoriesAr: [],
  fleet: DeliveryFleet.vendor,
);

/// A home kitchen with a branch of her own: there is somewhere to collect
/// from, but it is her home (0343), so the cart offers no pickup at all.
const _homeKitchen = Vendor(
  id: 'mom',
  nameEn: 'Umm Ahmed',
  nameAr: 'أم أحمد',
  typeEn: 'Home Food',
  typeAr: 'الأكل البيتي',
  typeCode: 'home_kitchen',
  etaMinMinutes: 35,
  etaMaxMinutes: 35,
  deliveryFeePiasters: 1000,
  status: VendorStatus.open,
  hoursLineEn: 'Open now',
  hoursLineAr: 'مفتوح دلوقتي',
  categoriesEn: [],
  categoriesAr: [],
  fleet: DeliveryFleet.marketak,
  branchName: 'home',
  branchAddress: 'Her street 4, Flat 12',
  branchPhones: ['01034300001'],
);

void main() {
  /// A view model whose cart has a price; the tests wait for that price the way
  /// the screen does.
  Future<CartViewModel> build(
    CartRepository cart, [
    OrdersRepository? orders,
  ]) async {
    final vm = CartViewModel(
      cartRepository: cart,
      promoRepository: const FakePromoRepository(),
      ordersRepository: orders ?? InMemoryOrdersRepository(),
      quoteSource: FixtureQuoteSource(cart),
    );
    await pumpEventQueue();
    return vm;
  }

  group('CartViewModel pickup', () {
    test('pickup takes the delivery fee out of the total', () async {
      final vm = await build(InMemoryCartRepository.fixture());
      addTearDown(vm.dispose);

      final deliveryFee = vm.summary.deliveryPiasters;
      final deliveryTotal = vm.summary.totalPiasters;
      expect(deliveryFee, greaterThan(0));

      vm.setFulfilment(Fulfilment.pickup);

      await pumpEventQueue();

      expect(vm.pickup, isTrue);
      expect(vm.summary.deliveryPiasters, 0);
      expect(vm.summary.totalPiasters, deliveryTotal! - deliveryFee!);
    });

    test('a pickup order is placed with no address needed', () async {
      final vm = await build(
        InMemoryCartRepository.fixture(),
        _DeliveryNeedsAddressRepository(),
      );
      addTearDown(vm.dispose);

      // a delivery order with no stored address stops at the gate
      await vm.placeOrder();
      expect(vm.needsAddress, isTrue);
      expect(vm.needsProfile, isTrue);

      // the same cart, collected: nothing to deliver, so it goes through
      vm.setFulfilment(Fulfilment.pickup);
      await pumpEventQueue();
      await vm.placeOrder();

      expect(vm.placementFailed, isFalse);
      expect(vm.placedOrder, isNotNull);
    });

    test('placement sends the choice the customer made', () async {
      final orders = InMemoryOrdersRepository();
      final vm = await build(InMemoryCartRepository.fixture(), orders);
      addTearDown(vm.dispose);

      vm.setFulfilment(Fulfilment.pickup);

      await pumpEventQueue();
      await vm.placeOrder();

      expect(orders.lastPlacedOrder?.fulfilment, Fulfilment.pickup);
    });

    test('a second vendor makes the cart uncollectable, so it falls back to '
        'delivery', () async {
      final cart = InMemoryCartRepository.fixture();
      final vm = await build(cart);
      addTearDown(vm.dispose);

      vm.setFulfilment(Fulfilment.pickup);

      await pumpEventQueue();
      expect(vm.pickup, isTrue);

      cart.addItem(
        _branchlessVendor,
        FakeCatalogRepository.fixtureProduct('falafel'),
      );

      expect(vm.pickupAvailable, isFalse);
      expect(vm.pickup, isFalse);
    });

    test('the slot the customer chose is what the order carries', () async {
      final orders = InMemoryOrdersRepository();
      final vm = await build(InMemoryCartRepository.fixture(), orders);
      addTearDown(vm.dispose);

      final slot = DateTime.now().add(const Duration(hours: 2));
      vm.setScheduledFor(slot);
      await pumpEventQueue();
      expect(vm.scheduledFor, slot);

      await vm.placeOrder();
      expect(orders.lastPlacedOrder?.scheduledFor, slot);
    });

    test('a slot in the past is not a slot', () async {
      final orders = InMemoryOrdersRepository();
      final vm = await build(InMemoryCartRepository.fixture(), orders);
      addTearDown(vm.dispose);

      vm.setScheduledFor(DateTime.now().subtract(const Duration(minutes: 5)));
      await pumpEventQueue();
      expect(vm.scheduledFor, isNull);
    });

    test('a home kitchen is not collected from, even with a branch', () async {
      final cart = InMemoryCartRepository(
        seed: [
          CartVendorPart(
            vendor: _homeKitchen,
            lines: [
              CartLine(
                product: FakeCatalogRepository.fixtureProduct('falafel'),
                quantity: 1,
              ),
            ],
          ),
        ],
      );
      final vm = await build(cart);
      addTearDown(vm.dispose);

      expect(vm.pickupAvailable, isFalse);

      // and the choice is refused, so the cart stays a delivery order
      vm.setFulfilment(Fulfilment.pickup);
      await pumpEventQueue();
      expect(vm.pickup, isFalse);
    });

    test('a vendor with no branch cannot be collected from', () async {
      final cart = InMemoryCartRepository(
        seed: [
          CartVendorPart(
            vendor: _branchlessVendor,
            lines: [
              CartLine(
                product: FakeCatalogRepository.fixtureProduct('falafel'),
                quantity: 1,
              ),
            ],
          ),
        ],
      );
      final vm = await build(cart);
      addTearDown(vm.dispose);

      expect(vm.pickupAvailable, isFalse);

      // the choice is refused, so the cart stays a delivery order
      vm.setFulfilment(Fulfilment.pickup);
      await pumpEventQueue();
      expect(vm.pickup, isFalse);
    });
  });
}
