import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// Counts order reads so a test can see a refresh actually happen.
class _CountingOrders implements OrdersRepository {
  _CountingOrders(this._inner);

  final InMemoryOrdersRepository _inner;
  int reads = 0;
  bool fail = false;

  @override
  Future<OrdersData> fetchOrders() {
    reads++;
    if (fail) throw StateError('read failed');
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

Widget _host(OrdersRepository repository) => MaterialApp(
  localizationsDelegates: const [
    ...OrdersLocalizations.localizationsDelegates,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: OrdersLocalizations.supportedLocales,
  home: Scaffold(body: OrdersBody(repository: repository)),
);

void main() {
  test('refresh re-reads the orders and keeps them on screen', () async {
    final repository = _CountingOrders(InMemoryOrdersRepository());
    final vm = OrdersViewModel(repository: repository);
    addTearDown(vm.dispose);
    await vm.load();
    expect(repository.reads, 1);
    expect(await vm.refresh(), isTrue);
    expect(repository.reads, 2);
    expect(vm.data, isNotNull);
    expect(vm.failed, isFalse);
  });

  test('a failed refresh keeps the orders the customer sees', () async {
    final repository = _CountingOrders(InMemoryOrdersRepository());
    final vm = OrdersViewModel(repository: repository);
    addTearDown(vm.dispose);
    await vm.load();
    final before = vm.data;
    repository.fail = true;
    expect(await vm.refresh(), isFalse);
    expect(vm.data, same(before));
    expect(vm.failed, isFalse);
  });

  testWidgets('pulling the orders list down re-reads it', (tester) async {
    final repository = _CountingOrders(InMemoryOrdersRepository());
    await tester.pumpWidget(_host(repository));
    await tester.pump(const Duration(seconds: 1));
    expect(repository.reads, 1);
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));
    expect(repository.reads, 2);
    // let the indicator retract so no timer outlives the test
    await tester.pump(const Duration(seconds: 1));
  });
}
