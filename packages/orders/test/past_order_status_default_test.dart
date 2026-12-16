import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

/// An order the server has no derived status for is not a delivered order.
///
/// `pastOrder` used to answer 'delivered' when `derived_status` was null, which
/// turned a missing answer into the best possible one: a card that says the
/// food arrived when nobody knows whether it did. The default is the first step
/// of every flow instead, which is what a part that has just been placed is.
void main() {
  Map<String, dynamic> row({String? status}) => {
    'id': 'af107049-0000-4000-8000-0000000000ff',
    // present and null is what PostgREST sends for a column nobody has set
    'derived_status': status,
    'placed_at': '2026-12-05T05:24:00+00:00',
    'items_total': 34000,
    'total_payable': 36500,
    'order_parts': [
      {
        'id': 'p1',
        'vendor_id': 'v1',
        'flow_code': 'delivery_platform',
        'status_code': 'placed',
        'items_total': 34000,
        'vendors': {'name': {'ar': 'مطعم', 'en': 'Resto'}},
        'order_items': [
          {'quantity': 1, 'unit_price': 34000, 'line_total': 34000},
        ],
      },
    ],
  };

  test('a missing derived status reads as placed, never as delivered', () {
    expect(OrdersMapper.pastOrder(row()).statusCode, 'placed');
    expect(OrdersMapper.pastOrder(row(status: 'refused')).statusCode, 'refused');
    expect(OrdersMapper.pastOrder(row(status: 'delivered')).statusCode,
        'delivered');
  });
}
