import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

void main() {
  test('load fetches the tracking detail once', () async {
    final vm = OrderTrackingViewModel(repository: InMemoryOrdersRepository());
    addTearDown(vm.dispose);
    expect(vm.detail, isNull);

    await vm.load();

    expect(vm.failed, isFalse);
    expect(vm.detail!.displayId, '1042');
    expect(vm.selectedPart, 0);
  });

  test('selectPart switches the vendor tab and notifies', () async {
    final vm = OrderTrackingViewModel(repository: InMemoryOrdersRepository());
    addTearDown(vm.dispose);
    await vm.load();
    var notified = 0;
    vm.addListener(() => notified++);

    vm.selectPart(1);
    vm.selectPart(1); // same tab: no extra notification

    expect(vm.selectedPart, 1);
    expect(notified, 1);
  });

  test('a failed load shows the error and retry recovers', () async {
    final repository = _FlakyRepository();
    final vm = OrderTrackingViewModel(repository: repository);
    addTearDown(vm.dispose);

    await vm.load();
    expect(vm.failed, isTrue);
    expect(vm.detail, isNull);

    repository.failing = false;
    await vm.retry();
    expect(vm.failed, isFalse);
    expect(vm.detail, isNotNull);
  });

  test('placing an order refetches and clamps the selected tab', () async {
    final repository = InMemoryOrdersRepository();
    final vm = OrderTrackingViewModel(repository: repository);
    addTearDown(vm.dispose);
    await vm.load();
    vm.selectPart(1);

    await repository.placeOrder(
      const PlacedOrder(
        vendorCount: 1,
        itemCount: 1,
        totalPiasters: 5000,
        parts: [
          PlacedOrderPart(
            vendorNameEn: 'Zaghloul Market',
            vendorNameAr: 'زغلول ماركت',
            itemCount: 1,
            totalPiasters: 5000,
          ),
        ],
      ),
    );
    await Future<void>.delayed(const Duration(seconds: 1));

    expect(vm.detail!.displayId, '1043');
    expect(vm.detail!.parts, hasLength(1));
    expect(vm.selectedPart, 0);
  });
}

class _FlakyRepository extends InMemoryOrdersRepository {
  bool failing = true;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() {
    if (failing) throw StateError('network down');
    return super.fetchActiveOrderTracking();
  }
}
