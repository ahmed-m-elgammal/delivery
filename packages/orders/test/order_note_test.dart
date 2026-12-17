import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

/// The customer's note for their own order (orders.note, 0232).
///
/// The order read selected an explicit column list with no note in it, so
/// nothing could display what the customer wrote - not the tracking screen,
/// which is where they check what the kitchen and the rider were told. The
/// column is in the read and the mapper hands it to the screen; these pin the
/// mapper's half, and the read is pinned in the gateway's own file.
Map<String, dynamic> _order({String? note}) => {
  'id': 'af107049-0000-4000-8000-000000000001',
  'derived_status': 'placed',
  'placed_at': '2026-12-05T05:24:00+00:00',
  'items_total': 34000,
  'total_payable': 36500,
  'note': note,
  'order_parts': [
    {
      'id': 'p1',
      'vendor_id': 'v1',
      'flow_code': 'delivery_platform',
      'items_total': 34000,
      'vendors': {'ar': 'أبو طارق', 'en': 'Abu Tarek'},
      'order_items': [
        {'quantity': 1, 'unit_price': 34000, 'line_total': 34000},
      ],
    },
  ],
  'order_events': [
    {
      'part_id': 'p1',
      'status_code': 'placed',
      'at': '2026-12-05T05:24:00+00:00',
    },
  ],
};

final _steps = [
  {
    'flow_code': 'delivery_platform',
    'code': 'placed',
    'position': 10,
    'text_key': 'status.placed',
    'kind': 'normal',
    'is_terminal': false,
  },
];

OrderTrackingDetail _tracking(Map<String, dynamic> order) =>
    OrdersMapper.tracking(order, _steps, cancelWindowMin: 5);

void main() {
  test('the note the customer wrote reaches the tracking screen', () {
    final detail = _tracking(_order(note: 'Please ring twice, the lift is broken.'));
    expect(detail.note, 'Please ring twice, the lift is broken.');
  });

  test('an order with no note reads none, not an empty line', () {
    expect(_tracking(_order()).note, isNull);
    // and neither does a note that is only spaces
    expect(_tracking(_order(note: '   ')).note, isNull);
  });

  test('the note is trimmed, so the screen prints the words and no padding', () {
    expect(_tracking(_order(note: '  extra tahini  ')).note, 'extra tahini');
  });
}
