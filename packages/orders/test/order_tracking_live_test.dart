import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// A live source that records what the screen asked for and lets the test
/// push a change through, the way Realtime would.
class _FakeLiveSource implements LiveOrderSource {
  int watches = 0;
  int cancels = 0;
  void Function()? onChange;

  @override
  Future<OrderLiveSubscription?> watchActiveOrder(
    void Function() onChange,
  ) async {
    watches++;
    this.onChange = onChange;
    return _FakeSubscription(this);
  }

  void push() => onChange?.call();
}

class _FakeSubscription implements OrderLiveSubscription {
  _FakeSubscription(this._source);

  final _FakeLiveSource _source;

  @override
  Future<void> cancel() async => _source.cancels++;
}

/// Counts the tracking reads the subscription triggers.
class _CountingRepository implements OrdersRepository {
  _CountingRepository(this._inner);

  final InMemoryOrdersRepository _inner;
  int reads = 0;

  @override
  ValueListenable<int> get revision => _inner.revision;

  @override
  Future<OrdersData> fetchOrders() => _inner.fetchOrders();

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      _inner.placeOrder(order);

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() {
    reads++;
    return _inner.fetchActiveOrderTracking();
  }

  @override
  Future<void> cancelOrder() => _inner.cancelOrder();
}

void main() {
  test(
    'the screen watches the live order once, after the first read',
    () async {
      final live = _FakeLiveSource();
      final repo = _CountingRepository(InMemoryOrdersRepository());
      final vm = OrderTrackingViewModel(repository: repo, live: live);
      addTearDown(vm.dispose);

      expect(live.watches, 0); // nothing before the first load
      await vm.load();
      await vm.load(); // a rebuild is not a second subscription

      expect(live.watches, 1);
      expect(repo.reads, 1);
    },
  );

  test('a change on the order refetches the tracking read', () async {
    final live = _FakeLiveSource();
    final repo = _CountingRepository(InMemoryOrdersRepository());
    final vm = OrderTrackingViewModel(repository: repo, live: live);
    addTearDown(vm.dispose);
    await vm.load();
    expect(repo.reads, 1);

    live.push();
    await Future<void>.delayed(Duration.zero);

    expect(repo.reads, 2);
    expect(vm.detail!.displayId, '1042');
  });

  test('closing the screen cancels the subscription', () async {
    final live = _FakeLiveSource();
    final vm = OrderTrackingViewModel(
      repository: InMemoryOrdersRepository(),
      live: live,
    );
    await vm.load();
    expect(live.cancels, 0);

    vm.dispose();
    await Future<void>.delayed(Duration.zero);

    expect(live.cancels, 1);
    // a change that lands after the screen closed touches nothing
    live.push();
    await Future<void>.delayed(Duration.zero);
  });

  test('nothing live opens no subscription', () async {
    final live = _FakeLiveSource();
    final vm = OrderTrackingViewModel(
      repository: _EmptyRepository(),
      live: live,
    );
    addTearDown(vm.dispose);

    await vm.load();

    expect(vm.isEmpty, isTrue);
    expect(live.watches, 0);
  });

  test(
    'a failing subscription leaves the read the screen already has',
    () async {
      final vm = OrderTrackingViewModel(
        repository: InMemoryOrdersRepository(),
        live: _RefusingLiveSource(),
      );
      addTearDown(vm.dispose);

      await vm.load();

      expect(vm.failed, isFalse);
      expect(vm.detail!.displayId, '1042');
    },
  );
}

/// The tracking read with nothing live.
class _EmptyRepository implements OrdersRepository {
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  @override
  ValueListenable<int> get revision => _revision;

  @override
  Future<OrdersData> fetchOrders() => throw UnimplementedError();

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw UnimplementedError();

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() => throw UnimplementedError();
}

class _RefusingLiveSource implements LiveOrderSource {
  @override
  Future<OrderLiveSubscription?> watchActiveOrder(void Function() onChange) =>
      throw StateError('realtime unavailable');
}
