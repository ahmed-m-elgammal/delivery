import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';

import 'support/fake_pool.dart';

void main() {
  RiderPoolViewModel vm(FakePool p) =>
      RiderPoolViewModel(pool: p, pollEvery: const Duration(hours: 1));

  test('reads orders, the rider and the cap the server sent', () async {
    final m = vm(FakePool([poolPayload(orders: [poolCard(), poolCard(id: 'o2')])]));
    await m.start();
    expect(m.status, RiderPoolStatus.ready);
    expect(m.orders.length, 2);
    expect(m.online, isTrue);
    expect(m.atCap, isFalse);
    m.dispose();
  });

  test('a two-vendor order is one order with two vendors', () async {
    final m = vm(FakePool([
      poolPayload(orders: [
        poolCard(vendors: [poolVendor(), poolVendor(en: 'Cairo Sweets')]),
      ]),
    ]));
    await m.start();
    expect(m.orders.length, 1);
    expect(m.orders.single.vendors.length, 2);
    m.dispose();
  });

  test('at the cap when the server says so', () async {
    final m = vm(FakePool([poolPayload(active: 1, max: 1)]));
    await m.start();
    expect(m.atCap, isTrue);
    m.dispose();
  });

  test('a claim that lands re-reads the pool', () async {
    final pool = FakePool([poolPayload()]);
    final m = vm(pool);
    await m.start();
    expect(await m.claim('o1'), isTrue);
    expect(pool.claimed, ['o1']);
    expect(pool.loads, 2);
    m.dispose();
  });

  test('each refusal becomes its own failure', () async {
    final cases = {
      const PoolTakenException(): PoolClaimFailure.taken,
      const PoolCapException(): PoolClaimFailure.capReached,
      const PoolOfflineException(): PoolClaimFailure.offline,
      const PoolVendorRiderException(): PoolClaimFailure.vendorRider,
    };
    for (final e in cases.entries) {
      final pool = FakePool([poolPayload()])..claimThrows = e.key;
      final m = vm(pool);
      await m.start();
      expect(await m.claim('o1'), isFalse);
      expect(m.claimFailure, e.value);
      m.dispose();
    }
  });

  test('vendor-linked rider is not shown a not-a-rider state', () async {
    final m = vm(FakePool([poolPayload()])
      ..loadThrows = const PoolVendorRiderException());
    await m.start();
    expect(m.status, RiderPoolStatus.vendorRider);
    m.dispose();
  });

  test('first failed read is an error, later failures are stale', () async {
    final pool = FakePool([poolPayload()])..loadThrows = Exception('down');
    final m = vm(pool);
    await m.start();
    expect(m.status, RiderPoolStatus.error);
    pool.loadThrows = null;
    await m.refresh();
    expect(m.status, RiderPoolStatus.ready);
    pool.loadThrows = Exception('again');
    await m.refresh();
    expect(m.stale, isTrue);
    expect(m.orders, isNotEmpty);
    m.dispose();
  });
}
