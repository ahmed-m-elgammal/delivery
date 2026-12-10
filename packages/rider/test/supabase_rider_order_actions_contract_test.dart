
import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:test_harness/test_harness.dart';

import 'support/rider_wire_payloads.dart';

/// `SupabaseRiderOrderActions` against what `rider_order_action` and
/// `rider_drop_order` really answer. The step names it sends are the ones the
/// status config defines; a rename on either side fails here.
void main() {
  const action = '/rest/v1/rpc/rider_order_action';
  const drop = '/rest/v1/rpc/rider_drop_order';

  late SupabaseClient client;
  late RecordedPostgrest recorded;

  SupabaseRiderOrderActions writing(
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
    return SupabaseRiderOrderActions(client);
  }

  test('a step answers the card it moved, at its new step', () async {
    final card = await writing({
      action: riderActionPayload,
    }).advance('c0a14000-0000-4000-8000-000000000001', 'picked_up');

    expect(recorded.paths, [action]);
    expect(recorded.paramsTo(action), {
      'p_part_id': 'c0a14000-0000-4000-8000-000000000001',
      'p_action': 'picked_up',
    });
    expect(card.partId, 'c0a14000-0000-4000-8000-000000000001');
    expect(card.status, 'picked_up');
    expect(card.number, 'MK-000008');
    expect(card.vendorNameEn, 'Nile Grill');
    expect(card.customerName, 'Nour Hassan');
    expect(card.cashPiasters, 1000);
    expect(card.lines.single.nameEn, 'Mixed grill');
  });

  test('a drop answers the bags it handed back', () async {
    await writing({drop: riderDropPayload}).drop(
      'c0a14000-0000-4000-8000-000000000003',
    );

    expect(recorded.paths, [drop]);
    expect(recorded.paramsTo(drop), {
      'p_part_id': 'c0a14000-0000-4000-8000-000000000003',
    });
  });

  test('every refusal the server raises becomes its own exception', () async {
    Future<void> refuses(String code, Matcher expected) async {
      await expectLater(
        writing({action: raisedBody(code)}, status: 400).advance('p', 'picked_up'),
        throwsA(expected),
        reason: code,
      );
      await expectLater(
        writing({drop: raisedBody(code)}, status: 400).drop('p'),
        throwsA(expected),
        reason: '$code on a drop',
      );
    }

    await refuses(riderRefusalWrongStep, isA<WrongStepException>());
    await refuses(riderRefusalAfterPickup, isA<AfterPickupException>());
    await refuses(riderRefusalNotYourOrder, isA<NotYourOrderException>());
    await refuses(riderRefusalNotARider, isA<NotARiderException>());
  });
}
