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

  test('nothing live is the empty state, not a spinner', () async {
    final vm = OrderTrackingViewModel(repository: _EmptyRepository());
    addTearDown(vm.dispose);
    expect(vm.isEmpty, isFalse); // still loading
    await vm.load();
    expect(vm.isEmpty, isTrue);
    expect(vm.failed, isFalse);
  });

  test('cancel closes the order and refetches the cancelled steps', () async {
    final clock = DateTime(2025, 12, 3, 20, 1);
    final repository = InMemoryOrdersRepository(now: () => clock);
    await repository.placeOrder(_oneVendor);
    final vm = OrderTrackingViewModel(repository: repository);
    addTearDown(vm.dispose);
    await vm.load();
    expect(vm.cancelAvailable, isTrue);

    await vm.cancel();
    await Future<void>.delayed(const Duration(seconds: 2));

    expect(vm.cancelFailed, isFalse);
    expect(vm.detail!.parts.single.isStopped, isTrue);
    expect(vm.detail!.parts.single.currentStep.code, 'cancelled');
    expect(vm.cancelAvailable, isFalse);
  });

  test('a failed cancel call shows the inline error and can retry', () async {
    final clock = DateTime(2025, 12, 3, 20, 1);
    final repository = _CancelFailsRepository(now: () => clock);
    await repository.placeOrder(_oneVendor);
    final vm = OrderTrackingViewModel(repository: repository);
    addTearDown(vm.dispose);
    await vm.load();

    await vm.cancel();

    expect(vm.cancelFailed, isTrue);
    expect(vm.cancelAvailable, isTrue);
  });

  test('a refusal the server explained closes the cancel', () async {
    final clock = DateTime(2025, 12, 3, 20, 1);
    final repository = _CancelRefusedRepository(now: () => clock);
    await repository.placeOrder(_oneVendor);
    final vm = OrderTrackingViewModel(repository: repository);
    addTearDown(vm.dispose);
    await vm.load();
    expect(vm.cancelAvailable, isTrue);

    await vm.cancel();

    // the server's answer is what the row closes on, and it is not a retry
    expect(vm.cancelRefusal, CancelRefusal.shopAccepted);
    expect(vm.cancelAvailable, isFalse);
    expect(vm.cancelFailed, isFalse);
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
    await Future<void>.delayed(const Duration(seconds: 2));

    expect(vm.detail!.displayId, '1043');
    expect(vm.detail!.parts, hasLength(1));
    expect(vm.selectedPart, 0);
  });
}

class _EmptyRepository extends InMemoryOrdersRepository {
  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;
}

class _CancelRefusedRepository extends InMemoryOrdersRepository {
  _CancelRefusedRepository({super.now});

  @override
  Future<void> cancelOrder() async =>
      throw const CancelRefused(CancelRefusal.shopAccepted);
}

class _CancelFailsRepository extends InMemoryOrdersRepository {
  _CancelFailsRepository({super.now});

  @override
  Future<void> cancelOrder() => throw StateError('network down');
}

const _oneVendor = PlacedOrder(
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
);

class _FlakyRepository extends InMemoryOrdersRepository {
  bool failing = true;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() {
    if (failing) throw StateError('network down');
    return super.fetchActiveOrderTracking();
  }
}
