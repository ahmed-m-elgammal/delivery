import 'package:orders/orders.dart';

import 'package:core/core.dart';
import 'package:orders/orders_testing.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('view model loads fixture orders data', () async {
    final vm = OrdersViewModel(repository: InMemoryOrdersRepository());
    expect(vm.data, isNull);
    expect(vm.failed, isFalse);

    await vm.load();

    expect(vm.failed, isFalse);
    final data = vm.data;
    expect(data, isNotNull);
    expect(data!.activeOrder, isNotNull);
    expect(data.pastOrders, hasLength(5));
  });

  test('placeOrder replaces the in-flight order and counts up from '
      '1043', () async {
    final repository = InMemoryOrdersRepository();
    final vm = OrdersViewModel(repository: repository);
    await vm.load();
    expect(vm.data!.activeOrder!.displayId, '1042');

    final placed = await repository.placeOrder(
      const PlacedOrder(
        vendorCount: 1,
        itemCount: 2,
        totalPiasters: 11000,
        parts: [
          PlacedOrderPart(
            vendorNameEn: 'Abu Tarek Restaurant',
            vendorNameAr: 'مطعم أبو طارق',
            itemCount: 2,
            totalPiasters: 9500,
          ),
        ],
      ),
    );

    expect(placed.displayId, '1043');
    expect(placed.status, OrderStatus.preparing);
    expect(placed.vendorCount, 1);
    expect(placed.itemCount, 2);
    expect(placed.totalPiasters, 11000);
    expect(placed.payment, PaymentMethod.cashOnDelivery);

    // the view model refetches on the revision bump (the orders tab
    // survives in the home IndexedStack, so load() alone would be
    // stale after a placement)
    await Future<void>.delayed(AppDuration.medium * 2);
    expect(vm.data!.activeOrder!.displayId, '1043');
    expect(vm.data!.pastOrders, hasLength(5));

    // the placed order is trackable: one part, one Placed step
    final tracking = await repository.fetchActiveOrderTracking();
    expect(tracking!.displayId, '1043');
    expect(tracking.overallStep, OrderTrackingStep.placed);
    expect(tracking.cancelAvailable, isTrue);
    expect(tracking.parts, hasLength(1));
    expect(tracking.parts.single.steps.single.step, OrderTrackingStep.placed);
  });

  test('tracking fixture mirrors wireframe 4-tracking', () async {
    final repository = InMemoryOrdersRepository();
    final tracking = (await repository.fetchActiveOrderTracking())!;

    expect(tracking.displayId, '1042');
    expect(tracking.parts, hasLength(2));
    // headline is the least-advanced part's step
    expect(tracking.overallStep, OrderTrackingStep.onTheWay);
    expect(tracking.cancelAvailable, isFalse);
    expect(tracking.parts[0].currentStep, OrderTrackingStep.delivered);
    expect(tracking.parts[1].currentStep, OrderTrackingStep.onTheWay);
  });

  test('fixture money is integer piasters', () async {
    final vm = OrdersViewModel(repository: InMemoryOrdersRepository());
    await vm.load();
    final data = vm.data!;
    expect(data.activeOrder!.totalPiasters, 24125);
    expect(data.pastOrders.map((order) => order.totalPiasters), [
      9500,
      24000,
      6000,
      9500,
      18000,
    ]);
  });

  test('filters: all shows both, active hides past, delivered hides '
      'active', () async {
    final vm = OrdersViewModel(repository: InMemoryOrdersRepository());
    await vm.load();

    expect(vm.filter, OrdersFilter.all);
    expect(vm.activeOrder, isNotNull);
    expect(vm.pastOrders, hasLength(5));

    vm.selectFilter(OrdersFilter.active);
    expect(vm.activeOrder, isNotNull);
    expect(vm.pastOrders, isEmpty);

    vm.selectFilter(OrdersFilter.delivered);
    expect(vm.activeOrder, isNull);
    expect(vm.pastOrders, hasLength(5));

    vm.selectFilter(OrdersFilter.all);
    expect(vm.activeOrder, isNotNull);
    expect(vm.pastOrders, hasLength(5));
  });
}
