import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';

import 'support/fake_orders.dart';

void main() {
  test('the delivery fee is its own field and never part of the cash', () {
    final snap = RiderOrdersSnapshot.fromJson(
      payload(
        [card(cash: 18500, fee: 3125, feeCollected: true)],
        hasActivePart: true,
      ),
    );
    final o = snap.orders.single;
    expect(o.cashPiasters, 18500);
    expect(o.deliveryFeePiasters, 3125);
    expect(o.deliveryFeeCollected, isTrue);
    expect(o.itemsPiasters, 19500);
  });

  test('the door figure is the server\'s field, never a sum of ours', () {
    final due = RiderOrder.fromJson(card(cash: 18500, fee: 3125));
    expect(due.cashToCollectPiasters, 21625);
    final paid = RiderOrder.fromJson(
      card(cash: 18500, fee: 3125, feeCollected: true),
    );
    expect(paid.cashToCollectPiasters, 18500);
    // The server can also refuse to name one (0093): another part could be
    // delivered first and take the fee. Then the field is null, and the food
    // cash must not be turned into cash plus fee by the client.
    final open = RiderOrder.fromJson(
      card(cash: 18500, fee: 3125, totalUnknown: true),
    );
    expect(open.cashToCollectPiasters, isNull);
    expect(open.cashPiasters, 18500);
    expect(open.deliveryFeeCollected, isFalse);
  });

  test('a card keeps its vendor, branch, customer and lines', () {
    final o = RiderOrder.fromJson(card());
    expect(o.vendorName('en'), 'Nile Grill');
    expect(o.vendorName('ar'), 'مطعم النيل');
    expect(o.branchPhones, ['+201000000001']);
    expect(o.customerPhone, '+201000000002');
    expect(o.lines.single.quantity, 2);
    expect(o.readyAt, DateTime.utc(2026, 12, 5, 9, 48).toLocal());
  });

  test('a missing ready time stays null and missing lists stay empty', () {
    final o = RiderOrder.fromJson({'part_id': 'x'});
    expect(o.readyAt, isNull);
    expect(o.lines, isEmpty);
    expect(o.cashPiasters, 0);
  });
}
