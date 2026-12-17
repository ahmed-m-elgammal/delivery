import 'package:catalog/catalog_testing.dart';
import 'package:cart/cart.dart';
import 'package:promo/promo.dart';
import 'package:flutter/foundation.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:promo/promo_testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cart_quote_fake.dart';

/// Promo pricing seam that counts calls (double-tap guard test).
class CountingPromoRepository implements PromoRepository {
  int calls = 0;

  @override
  Future<PromoPrice?> price({
    required String code,
    required List<PromoLine> lines,
    required int deliveryFeePiasters,
    int vendorDiscountPiasters = 0,
  }) {
    calls++;
    return const FakePromoRepository().price(
      code: code,
      lines: lines,
      deliveryFeePiasters: deliveryFeePiasters,
      vendorDiscountPiasters: vendorDiscountPiasters,
    );
  }
}

/// A view model whose cart has a price on it. The quote is what the screen
/// draws, so the tests wait for the read the way the screen does.
Future<CartViewModel> buildVm([
  InMemoryCartRepository? repo,
  OrdersRepository? orders,
]) async {
  final cart = repo ?? InMemoryCartRepository.fixture();
  final vm = CartViewModel(
    cartRepository: cart,
    promoRepository: const FakePromoRepository(),
    ordersRepository: orders ?? InMemoryOrdersRepository(),
    quoteSource: FixtureQuoteSource(cart),
  );
  await pumpEventQueue();
  return vm;
}

/// Orders seam that always throws, for the placement-failure path
/// (reviewer B23).
class _ThrowingOrdersRepository implements OrdersRepository {
  int calls = 0;
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  @override
  ValueListenable<int> get revision => _revision;

  @override
  Future<OrdersData> fetchOrders() =>
      throw UnimplementedError('placement tests never fetch');

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) {
    calls++;
    throw StateError('network down');
  }

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() =>
      throw UnimplementedError('placement tests never track');

  @override
  Future<void> cancelOrder() =>
      throw UnimplementedError('placement tests never cancel');
}

void main() {
  group('CartViewModel', () {
    test('totals come from the fixture cart in integer piasters', () async {
      final vm = await buildVm();
      addTearDown(vm.dispose);

      // shawarma 70 EGP + falafel 25 EGP, delivery 15 EGP
      expect(vm.parts, hasLength(1));
      expect(vm.isEmpty, isFalse);
      expect(vm.summary.itemsTotalPiasters, 9500);
      expect(vm.summary.deliveryPiasters, 1500);
      expect(vm.summary.totalPiasters, 11000);
    });

    test('setQuantity updates the line and the totals', () async {
      final repo = InMemoryCartRepository.fixture();
      final vm = await buildVm(repo);
      addTearDown(vm.dispose);

      vm.setQuantity('abu-tarek', 'chicken-shawarma', 3);
      await pumpEventQueue();
      // 3 * 7000 + 2500 = 23500, plus 1500 delivery
      expect(vm.summary.itemsTotalPiasters, 23500);
      expect(vm.summary.totalPiasters, 25000);
      expect(repo.cart.value.itemCount, 4);
    });

    test('stepping down to 0 removes the line', () async {
      final repo = InMemoryCartRepository.fixture();
      final vm = await buildVm(repo);
      addTearDown(vm.dispose);

      vm.setQuantity('abu-tarek', 'falafel', 0);
      await pumpEventQueue();
      expect(vm.parts.single.lines, hasLength(1));
      expect(vm.summary.itemsTotalPiasters, 7000);
    });

    test('removing the last line empties the cart', () async {
      final repo = InMemoryCartRepository.fixture();
      final vm = await buildVm(repo);
      addTearDown(vm.dispose);

      vm.setQuantity('abu-tarek', 'chicken-shawarma', 0);
      await pumpEventQueue();
      vm.setQuantity('abu-tarek', 'falafel', 0);
      await pumpEventQueue();
      expect(vm.isEmpty, isTrue);
      expect(vm.parts, isEmpty);
      expect(repo.cart.value.itemCount, 0);
      expect(repo.cart.value.totalPiasters, 0);
    });

    test('special request note lives in the view model', () async {
      final vm = await buildVm();
      addTearDown(vm.dispose);

      expect(vm.note, '');
      vm.setNote('no spicy');
      expect(vm.note, 'no spicy');
      vm.setNote('call me when you arrive');
      expect(vm.note, 'call me when you arrive');
    });

    test('unknown ids are ignored', () async {
      final vm = await buildVm();
      addTearDown(vm.dispose);

      vm.setQuantity('no-such-vendor', 'chicken-shawarma', 5);
      await pumpEventQueue();
      vm.setQuantity('abu-tarek', 'no-such-product', 5);
      await pumpEventQueue();
      expect(vm.summary.itemsTotalPiasters, 9500);
    });

    group('promo apply flow', () {
      test('percent code discounts the delivery fee', () async {
        final vm = await buildVm();
        addTearDown(vm.dispose);

        await vm.applyPromo('jaylak20');
        expect(vm.appliedPromo?.code, 'JAYLAK20');
        expect(vm.promoInvalid, isFalse);
        // 20% of the 1500 delivery fee
        expect(vm.summary.discountPiasters, 300);
        expect(vm.summary.totalPiasters, 10700);
      });

      test('fixed code discounts the items subtotal', () async {
        final vm = await buildVm();
        addTearDown(vm.dispose);

        await vm.applyPromo('MARKETAK50');
        expect(vm.summary.discountPiasters, 5000);
        expect(vm.summary.totalPiasters, 6000);
      });

      test('unknown code sets the invalid state and keeps totals', () async {
        final vm = await buildVm();
        addTearDown(vm.dispose);

        await vm.applyPromo('NOPE');
        expect(vm.appliedPromo, isNull);
        expect(vm.promoInvalid, isTrue);
        expect(vm.summary.discountPiasters, 0);
        expect(vm.summary.totalPiasters, 11000);

        vm.promoTextChanged();
        expect(vm.promoInvalid, isFalse);
      });

      test('a new valid code replaces the applied one', () async {
        final vm = await buildVm();
        addTearDown(vm.dispose);

        await vm.applyPromo('JAYLAK20');
        await vm.applyPromo('MARKETAK50');
        expect(vm.appliedPromo?.code, 'MARKETAK50');
        expect(vm.summary.discountPiasters, 5000);
      });

      test('removePromo restores the undiscounted total', () async {
        final vm = await buildVm();
        addTearDown(vm.dispose);

        await vm.applyPromo('JAYLAK20');
        vm.removePromo();
        expect(vm.appliedPromo, isNull);
        expect(vm.summary.discountPiasters, 0);
        expect(vm.summary.totalPiasters, 11000);
      });

      test('fixed discount recalculates when the subtotal shrinks', () async {
        final repo = InMemoryCartRepository.fixture();
        final vm = await buildVm(repo);
        addTearDown(vm.dispose);

        await vm.applyPromo('MARKETAK50');
        expect(vm.summary.discountPiasters, 5000);

        // drop the 7000-piaster shawarma: subtotal falls to 2500,
        // below the fixed 5000 discount, so the cap kicks in
        vm.setQuantity('abu-tarek', 'chicken-shawarma', 0);
        await pumpEventQueue();
        expect(vm.summary.itemsTotalPiasters, 2500);
        // the backend prices the code again for the smaller cart
        await Future<void>.delayed(const Duration(milliseconds: 400));
        expect(vm.summary.discountPiasters, 2500);
        expect(vm.summary.totalPiasters, 1500);
      });

      test('a second apply while validating is ignored', () async {
        final counting = CountingPromoRepository();
        final cart = InMemoryCartRepository.fixture();
        final vm = CartViewModel(
          cartRepository: cart,
          promoRepository: counting,
          ordersRepository: InMemoryOrdersRepository(),
          quoteSource: FixtureQuoteSource(cart),
        );
        await pumpEventQueue();
        addTearDown(vm.dispose);

        final first = vm.applyPromo('JAYLAK20');
        expect(vm.promoApplying, isTrue);
        // double-tap: returns immediately without validating again
        final second = vm.applyPromo('MARKETAK50');
        await Future.wait([first, second]);
        expect(counting.calls, 1);
        expect(vm.appliedPromo?.code, 'JAYLAK20');
        expect(vm.promoApplying, isFalse);
      });

      test('empty input is ignored', () async {
        final vm = await buildVm();
        addTearDown(vm.dispose);

        await vm.applyPromo('   ');
        expect(vm.appliedPromo, isNull);
        expect(vm.promoInvalid, isFalse);
        expect(vm.promoApplying, isFalse);
      });
    });

    group('order placement', () {
      test('placing writes the order, clears the cart and resets '
          'promo and note', () async {
        final cart = InMemoryCartRepository.fixture();
        final orders = InMemoryOrdersRepository();
        final vm = await buildVm(cart, orders);
        addTearDown(vm.dispose);

        await vm.applyPromo('MARKETAK50');
        vm.setNote('no spicy');
        expect(vm.summary.totalPiasters, 6000);

        await vm.placeOrder();

        final placed = vm.placedOrder;
        expect(placed, isNotNull);
        expect(placed!.displayId, '1043');
        expect(placed.statusCode, 'preparing');
        expect(placed.vendorCount, 1);
        expect(placed.itemCount, 2);
        expect(placed.totalPiasters, 6000);
        expect(placed.payment, PaymentMethod.cashOnDelivery);

        // cart empty, promo and note reset for the next order
        expect(vm.isEmpty, isTrue);
        expect(cart.parts.value, isEmpty);
        expect(vm.appliedPromo, isNull);
        expect(vm.note, '');
        expect(vm.placing, isFalse);

        // the orders tab shows the new in-flight order
        final data = await orders.fetchOrders();
        expect(data.activeOrder!.displayId, '1043');

        // the repository received the draft end to end, note included
        // (reviewer N1)
        expect(orders.lastPlacedOrder!.note, 'no spicy');
        expect(orders.lastPlacedOrder!.totalPiasters, 6000);
      });

      test('a throwing repository resets the button and shows the '
          'error (B23)', () async {
        final throwing = _ThrowingOrdersRepository();
        final vm = await buildVm(null, throwing);
        addTearDown(vm.dispose);

        await vm.placeOrder();

        expect(vm.placedOrder, isNull);
        expect(vm.placing, isFalse);
        expect(vm.placementFailed, isTrue);
        expect(vm.isEmpty, isFalse);

        // the button stays usable: a retry reaches the repository
        await vm.placeOrder();
        expect(throwing.calls, 2);
      });

      test('a second tap while placing is ignored', () async {
        final cart = InMemoryCartRepository.fixture();
        final orders = InMemoryOrdersRepository();
        final vm = await buildVm(cart, orders);
        addTearDown(vm.dispose);

        final first = vm.placeOrder();
        expect(vm.placing, isTrue);
        // double-tap: returns immediately without placing again
        final second = vm.placeOrder();
        await Future.wait([first, second]);

        expect(vm.placedOrder!.displayId, '1043');
        expect(vm.placing, isFalse);
        final data = await orders.fetchOrders();
        expect(data.activeOrder!.displayId, '1043');
      });

      test('placing an empty cart or twice does nothing', () async {
        final cart = InMemoryCartRepository.fixture();
        final orders = InMemoryOrdersRepository();
        final vm = await buildVm(cart, orders);
        addTearDown(vm.dispose);

        final part = cart.parts.value.single;
        cart.clear();
        await vm.placeOrder();
        expect(vm.placedOrder, isNull);

        cart.addItem(part.vendor, part.lines.first.product);
        await pumpEventQueue();
        await vm.placeOrder();
        final first = vm.placedOrder;
        await vm.placeOrder();
        expect(vm.placedOrder, same(first));
        expect((await orders.fetchOrders()).activeOrder!.displayId, '1043');
      });
    });
  });
}
