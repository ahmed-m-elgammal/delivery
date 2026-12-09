import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:test_harness/test_harness.dart';

import 'support/rider_wire_payloads.dart';

/// `SupabaseRiderOrders` against the payload `rider_orders()` really returns.
///
/// Nothing here is written by hand except the expectations: the body in
/// `support/rider_wire_payloads.dart` is the function's answer from a real
/// database, so a column renamed or retyped in a migration fails this file
/// instead of the rider's phone. The path is asserted too: the client must ask
/// for `rider_orders`, because renaming the function breaks the app the same
/// way a renamed column does.
void main() {
  const rpc = '/rest/v1/rpc/rider_orders';

  late SupabaseClient client;
  late RecordedPostgrest recorded;

  SupabaseRiderOrders reading(
    Map<String, String> bodies, {
    int status = 200,
  }) {
    recorded = RecordedPostgrest(bodies, status: status);
    client = SupabaseClient(
      'https://recorded.supabase.co',
      'anon-key',
      httpClient: recorded,
    );
    addTearDown(client.dispose);
    return SupabaseRiderOrders(client);
  }

  test('reads both bags of one order from the payload the server sends', () async {
    final snapshot = await reading({rpc: riderOrdersPayload}).load();

    expect(recorded.paths, [rpc], reason: 'the client calls rider_orders');

    expect(
      snapshot.serverTime.isAtSameMomentAs(
        DateTime.parse('2026-12-09T14:59:15.044844+02:00'),
      ),
      isTrue,
      reason: 'the server clock, not the phone clock',
    );
    expect(snapshot.hasActivePart, isTrue);
    expect(snapshot.unfinished, isTrue);

    expect(snapshot.orders, hasLength(2));
    final grill = snapshot.orders.first;
    final market = snapshot.orders.last;

    // the ids the actions are taken on
    expect(grill.partId, 'c0a14000-0000-4000-8000-000000000001');
    expect(market.partId, 'c0a14000-0000-4000-8000-000000000002');
    expect(grill.number, 'MK-000008');
    expect(grill.status, 'ready');
    expect(market.status, 'ready');

    // both bags of one order, each with its own vendor, branch and food
    expect(grill.vendorNameEn, 'Nile Grill');
    expect(grill.vendorNameAr, 'مشويات النيل');
    expect(grill.branchName, 'Downtown');
    expect(grill.branchAddress, '5 Talaat Harb St');
    expect(grill.branchPhones, ['0223456789']);
    expect(market.vendorNameEn, 'Noor Market');
    expect(market.vendorNameAr, 'بقالة النور');
    expect(market.branchName, 'Zamalek');

    // the customer's details, which only a claimed card carries
    expect(grill.customerName, 'Nour Hassan');
    expect(grill.customerPhone, '01012345678');
    expect(grill.addressLine, '12 Nile St');

    // money: each bag's own food, the order's one fee on both cards, and no
    // total the server has not computed
    expect(grill.itemsPiasters, 1000);
    expect(grill.cashPiasters, 1000);
    expect(market.cashPiasters, 5000);
    expect(grill.deliveryFeePiasters, 3125);
    expect(market.deliveryFeePiasters, 3125);
    expect(grill.deliveryFeeCollected, isFalse);
    expect(grill.cashToCollectPiasters, isNull);

    // the item lines, as the card prints them
    expect(grill.lines, hasLength(1));
    expect(grill.lines.single.nameEn, 'Mixed grill');
    expect(grill.lines.single.nameAr, 'مشويات مشكلة');
    expect(grill.lines.single.variantEn, 'Meal');
    expect(grill.lines.single.note, 'no onions');
    expect(grill.lines.single.quantity, 1);
    expect(market.lines.single.nameEn, 'Water');
    expect(market.lines.single.quantity, 10);

    // the branch pin, so the pickup opens in maps
    expect(grill.branchLocation?.lat, closeTo(30.05, 0.0001));
    expect(grill.branchLocation?.lon, closeTo(31.24, 0.0001));
  });

  test('a payload without the server own has_active_part is a failed read', () async {
    final withoutFlag = riderOrdersPayload.replaceFirst(
      ', "has_active_part": true',
      '',
    );
    expect(
      withoutFlag,
      isNot(riderOrdersPayload),
      reason: 'the field is there to remove',
    );
    await expectLater(
      reading({rpc: withoutFlag}).load(),
      throwsA(isA<FormatException>()),
    );
  });

  test('the two refusals are read from the message the server raises', () async {
    await expectLater(
      reading({rpc: raisedBody(riderRefusalNotARider)}, status: 400).load(),
      throwsA(isA<NotARiderException>()),
    );
    await expectLater(
      reading({rpc: raisedBody(riderRefusalNotSignedIn)}, status: 400).load(),
      throwsA(isA<NotSignedInException>()),
    );
  });
}
