
import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:test_harness/test_harness.dart';

import 'support/rider_wire_payloads.dart';

/// `SupabaseRiderPool` against the payloads `rider_pool()` and `rider_claim()`
/// really return. The bodies in `support/rider_wire_payloads.dart` come from a
/// real database, so a renamed column or a changed unit fails here rather than
/// on a rider's phone. The function names and parameters are pinned too.
void main() {
  const pool = '/rest/v1/rpc/rider_pool';
  const claim = '/rest/v1/rpc/rider_claim';

  late SupabaseClient client;
  late RecordedPostgrest recorded;

  SupabaseRiderPool reading(Map<String, String> bodies, {int status = 200}) {
    recorded = RecordedPostgrest(bodies, status: status);
    client = SupabaseClient(
      'https://recorded.supabase.co',
      'anon-key',
      httpClient: recorded,
    );
    addTearDown(client.dispose);
    return SupabaseRiderPool(client);
  }

  test('the pool lists a two-vendor order as one card', () async {
    final snapshot = await reading({pool: riderPoolPayload}).load();

    expect(recorded.paths, [pool]);
    expect(snapshot.online, isTrue);
    expect(snapshot.activeClaims, 0);
    expect(snapshot.maxActiveClaims, 1);
    expect(snapshot.atCap, isFalse);
    expect(
      snapshot.serverTime.isAtSameMomentAs(
        DateTime.parse('2026-12-09T14:59:15.044844+02:00'),
      ),
      isTrue,
    );

    expect(snapshot.orders, hasLength(1));
    final order = snapshot.orders.single;
    expect(order.orderId, 'c0a13000-0000-4000-8000-000000000001');
    expect(order.number, 'MK-000008');
    // one claim takes both bags: the card names both vendors and counts both
    expect(order.vendors, hasLength(2));
    expect(order.vendors.first.nameEn, 'Nile Grill');
    expect(order.vendors.first.nameAr, 'مشويات النيل');
    expect(order.vendors.first.branchName, 'Downtown');
    expect(order.vendors.first.distanceM, 6753);
    expect(order.vendors.last.nameEn, 'Noor Market');
    expect(order.itemCount, 11);
    expect(order.distanceM, 6753);
    // the food of both bags, and the order's one fee named once
    expect(order.cashPiasters, 9125);
    expect(order.deliveryFeePiasters, 3125);
    expect(order.deliveryFeeCollected, isFalse);
    expect(order.needsPreparation, isTrue);
  });

  test('the claim answers one card per bag, with the customer on it', () async {
    final cards = await reading({
      claim: riderClaimPayload,
    }).claim('c0a13000-0000-4000-8000-000000000001');

    expect(recorded.paths, [claim]);
    expect(recorded.paramsTo(claim), {
      'p_order_id': 'c0a13000-0000-4000-8000-000000000001',
    });
    expect(cards, hasLength(2));
    expect(cards.first.partId, 'c0a14000-0000-4000-8000-000000000001');
    expect(cards.last.partId, 'c0a14000-0000-4000-8000-000000000002');
    expect(cards.first.vendorNameEn, 'Nile Grill');
    expect(cards.last.vendorNameEn, 'Noor Market');
    expect(cards.first.customerPhone, '01012345678');
    expect(cards.last.customerPhone, '01012345678');
    expect(cards.first.cashPiasters, 1000);
    expect(cards.last.cashPiasters, 5000);
    expect(cards.first.deliveryFeePiasters, 3125);
  });

  test('every refusal the server raises becomes its own exception', () async {
    Future<void> refuses(String code, Matcher expected) async {
      await expectLater(
        reading({pool: raisedBody(code)}, status: 400).load(),
        throwsA(expected),
        reason: code,
      );
    }

    await refuses(riderRefusalAlreadyTaken, isA<PoolTakenException>());
    await refuses(riderRefusalTooManyActive, isA<PoolCapException>());
    await refuses(riderRefusalNotOnline, isA<PoolOfflineException>());
    await refuses(riderRefusalVendorRider, isA<PoolVendorRiderException>());
    await refuses(riderRefusalNotARider, isA<NotARiderException>());
    await refuses(riderRefusalNotSignedIn, isA<NotSignedInException>());
  });
}
