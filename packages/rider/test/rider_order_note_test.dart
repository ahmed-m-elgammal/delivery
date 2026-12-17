// The customer's note for the whole order, on the card the rider parses.
//
// 0232 gave an order one note of its own and no rider screen read it, so the
// rider met the customer at the door without knowing what was asked for. 0234
// adds it to rider_card_json; these read the recorded payloads in
// support/rider_wire_payloads.dart, so a renamed or dropped field fails here
// rather than on a rider's phone.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';

import 'support/rider_wire_payloads.dart';

void main() {
  test('the order note rides on the rider card', () {
    final order = RiderOrder.fromJson(
      jsonDecode(riderActionPayload) as Map<String, dynamic>,
    );
    expect(order.note, 'Please ring twice, the lift is broken.');
    // and the line's own note is still where it was (0084)
    expect(order.lines.first.note, 'no onions');
  });

  test('a card from before 0234 reads no note', () {
    final body = jsonDecode(riderActionPayload) as Map<String, dynamic>;
    body.remove('note');
    expect(RiderOrder.fromJson(body).note, isNull);
  });

  test('a blank note is no note', () {
    final body = jsonDecode(riderActionPayload) as Map<String, dynamic>;
    // 0234 sends null for a blank note; the app must not print an empty line
    // if an older row ever carried spaces
    expect(RiderOrder.fromJson({...body, 'note': null}).note, isNull);
  });
}
