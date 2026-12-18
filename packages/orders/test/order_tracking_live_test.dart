import 'dart:async';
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
    'the screen watches once, and reads again when the stream is live',
    () async {
      final live = _FakeLiveSource();
      final repo = _CountingRepository(InMemoryOrdersRepository());
      final vm = OrderTrackingViewModel(repository: repo, live: live);
      addTearDown(vm.dispose);

      expect(live.watches, 0); // nothing before the first load
      await vm.load();
      await vm.load(); // a rebuild is not a second subscription

      expect(live.watches, 1);
      // two reads: the first paints the screen, the second closes the window
      // between that read and the live confirmation, where a change written by
      // the server reaches neither the snapshot nor the stream
      expect(repo.reads, 2);
    },
  );

  test('a change written while the screen connects still reaches it', () async {
    // the nightly's shape: the order moves between the screen's first read and
    // the stream being confirmed, so it is in neither the snapshot nor the
    // stream. The read after the confirmation is what catches it.
    final repo = _MovingRepository(
      const OrderTrackingDetail(
        displayId: 'MK-1',
        vendorCount: 1,
        itemCount: 2,
        totalPiasters: 9500,
        etaEn: 'about 25 min',
        parts: [],
        cancelWindowMin: 5,
      ),
    );
    final live = _WritingLiveSource(() {
      repo.detail = const OrderTrackingDetail(
        displayId: 'MK-1',
        vendorCount: 1,
        itemCount: 2,
        totalPiasters: 9500,
        etaEn: 'about 12 min',
        parts: [],
        cancelWindowMin: 5,
      );
    });
    final vm = OrderTrackingViewModel(repository: repo, live: live);
    addTearDown(vm.dispose);

    await vm.load();

    expect(live.watches, 1);
    expect(repo.reads, 2);
    expect(
      vm.detail?.etaEn,
      'about 12 min',
      reason: 'the change written during the connect must be on the screen',
    );
  });

  test('an older read landing late cannot put a stale step back', () async {
    // Reads overlap once events flow: the connect read is open, an event starts
    // another, and the older one finishes last. The newest must win, or the
    // screen puts the step it had before the change back.
    final repo = _HeldRepository();
    final live = _FakeLiveSource();
    final vm = OrderTrackingViewModel(repository: repo, live: live);
    addTearDown(vm.dispose);

    final loading = vm.load();
    await Future<void>.delayed(Duration.zero);
    repo.reads[0].complete(_detail('about 25 min'));
    await Future<void>.delayed(Duration.zero);
    // the stream is live and the connect read is open
    while (repo.reads.length < 2) {
      await Future<void>.delayed(Duration.zero);
    }
    // an event on the order starts a newer read while the connect read is open
    live.push();
    while (repo.reads.length < 3) {
      await Future<void>.delayed(Duration.zero);
    }
    repo.reads[2].complete(_detail('about 12 min'));
    await Future<void>.delayed(Duration.zero);
    // now the older connect read answers with what the server said before
    repo.reads[1].complete(_detail('about 25 min'));
    await loading;
    await Future<void>.delayed(Duration.zero);

    expect(
      vm.detail?.etaEn,
      'about 12 min',
      reason: 'the older read must not overwrite the newer one',
    );
  });

  test('a change on the order refetches the tracking read', () async {
    final live = _FakeLiveSource();
    final repo = _CountingRepository(InMemoryOrdersRepository());
    final vm = OrderTrackingViewModel(repository: repo, live: live);
    addTearDown(vm.dispose);
    await vm.load();
    // the first read paints, the second closes the connect window
    expect(repo.reads, 2);

    live.push();
    await Future<void>.delayed(Duration.zero);

    // one more read per change on the order, counted from where the load left it
    expect(repo.reads, 3);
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

/// A repository whose tracking read answers from a value the test moves, so a
/// change written while the screen is connecting shows up on the next read.
class _MovingRepository implements OrdersRepository {
  _MovingRepository(this.detail);

  OrderTrackingDetail detail;
  int reads = 0;

  @override
  ValueListenable<int> get revision => ValueNotifier<int>(0);

  @override
  Future<OrdersData> fetchOrders() async =>
      const OrdersData(activeOrder: null, pastOrders: []);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) async =>
      const ActiveOrderSummary(
        displayId: 'MK-1',
        statusCode: 'placed',
        vendorCount: 1,
        itemCount: 2,
        payment: PaymentMethod.cashOnDelivery,
      );

  @override
  Future<void> cancelOrder() async {}

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async {
    reads++;
    return detail;
  }
}

/// A live source that writes the change inside the connect window: the order
/// moves between the screen's first read and the confirmation, which is the
/// window the nightly caught.
class _WritingLiveSource implements LiveOrderSource {
  _WritingLiveSource(this.write);

  final void Function() write;
  int watches = 0;

  @override
  Future<OrderLiveSubscription?> watchActiveOrder(
    void Function() onChange,
  ) async {
    watches++;
    write();
    return _FakeSubscription(_FakeLiveSource());
  }
}

/// A repository whose reads the test completes by hand, so two of them can be
/// in the air at once and finish in the order the test chooses.
class _HeldRepository implements OrdersRepository {
  final List<Completer<OrderTrackingDetail?>> reads = [];

  @override
  ValueListenable<int> get revision => ValueNotifier<int>(0);

  @override
  Future<OrdersData> fetchOrders() async =>
      const OrdersData(activeOrder: null, pastOrders: []);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) async =>
      const ActiveOrderSummary(
        displayId: 'MK-1',
        statusCode: 'placed',
        vendorCount: 1,
        itemCount: 2,
        payment: PaymentMethod.cashOnDelivery,
      );

  @override
  Future<void> cancelOrder() async {}

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() {
    final completer = Completer<OrderTrackingDetail?>();
    reads.add(completer);
    return completer.future;
  }
}

OrderTrackingDetail _detail(String eta) => OrderTrackingDetail(
  displayId: 'MK-1',
  vendorCount: 1,
  itemCount: 2,
  totalPiasters: 9500,
  etaEn: eta,
  parts: const [],
  cancelWindowMin: 5,
);
