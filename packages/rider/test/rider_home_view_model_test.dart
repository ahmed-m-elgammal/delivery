import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';

import 'support/fake_orders.dart';

void main() {
  test('loads the orders', () async {
    final vm = RiderHomeViewModel(
      orders: FakeOrders([
        payload([card()], hasActivePart: true),
      ]),
    );
    expect(vm.status, RiderHomeStatus.loading);
    await vm.refresh();
    expect(vm.status, RiderHomeStatus.ready);
    expect(vm.orders, hasLength(1));
    expect(vm.stale, isFalse);
  });

  test('no orders is ready with an empty list, not an error', () async {
    final vm = RiderHomeViewModel(
      orders: FakeOrders([payload([], hasActivePart: false)]),
    );
    await vm.refresh();
    expect(vm.status, RiderHomeStatus.ready);
    expect(vm.orders, isEmpty);
  });

  test('a first load that fails is an error and retry recovers', () async {
    final vm = RiderHomeViewModel(
      orders: FakeOrders([
        Exception('offline'),
        payload([card()], hasActivePart: true),
      ]),
    );
    await vm.refresh();
    expect(vm.status, RiderHomeStatus.error);
    await vm.retry();
    expect(vm.status, RiderHomeStatus.ready);
  });

  test('a failed refresh keeps the last list and marks it stale', () async {
    final vm = RiderHomeViewModel(
      orders: FakeOrders([
        payload([card()], hasActivePart: true),
        Exception('offline'),
      ]),
    );
    await vm.refresh();
    await vm.refresh();
    expect(vm.status, RiderHomeStatus.ready);
    expect(vm.orders, hasLength(1));
    expect(vm.stale, isTrue);
  });

  test('a refused account is notARider and shows no orders', () async {
    final vm = RiderHomeViewModel(
      orders: FakeOrders([
        payload([card()], hasActivePart: true),
        const NotARiderException(),
      ]),
    );
    await vm.refresh();
    await vm.refresh();
    expect(vm.status, RiderHomeStatus.notARider);
    expect(vm.orders, isEmpty);
  });

  test('polls on the interval and stops when disposed', () async {
    final repo = FakeOrders([payload([], hasActivePart: false)]);
    final vm = RiderHomeViewModel(
      orders: repo,
      pollEvery: const Duration(milliseconds: 20),
    );
    await vm.start();
    await Future<void>.delayed(const Duration(milliseconds: 110));
    final seen = repo.calls;
    expect(seen, greaterThanOrEqualTo(3));
    vm.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(repo.calls, seen);
  });

  test('no session is signedOut, not an error with a retry', () async {
    final vm = RiderHomeViewModel(
      orders: FakeOrders([const NotSignedInException()]),
    );
    await vm.refresh();
    expect(vm.status, RiderHomeStatus.signedOut);
  });

  test('a read without a server time fails', () async {
    final vm = RiderHomeViewModel(
      orders: FakeOrders([
        {
          'orders': [card()],
        },
      ]),
    );
    await vm.refresh();
    expect(vm.status, RiderHomeStatus.error);
  });
}
