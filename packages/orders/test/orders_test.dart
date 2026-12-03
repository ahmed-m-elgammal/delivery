import 'package:orders/orders.dart';

import 'fake_orders_repository.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('view model loads fixture orders data', () async {
    final vm = OrdersViewModel(repository: const FakeOrdersRepository());
    expect(vm.data, isNull);
    expect(vm.failed, isFalse);

    await vm.load();

    expect(vm.failed, isFalse);
    final data = vm.data;
    expect(data, isNotNull);
    expect(data!.activeOrder, isNotNull);
    expect(data.pastOrders, hasLength(5));
  });

  test('fixture money is integer piasters', () async {
    final vm = OrdersViewModel(repository: const FakeOrdersRepository());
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
    final vm = OrdersViewModel(repository: const FakeOrdersRepository());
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
