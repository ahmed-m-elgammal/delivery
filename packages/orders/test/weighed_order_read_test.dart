// A line sold by the kilo has to come back weighed.
//
// 0369 writes ordered_grams on the line, and 0370 prices it. The customer's
// past order reads the same line back: without ordered_grams, "Order again"
// rebuilds a weighed line with no amount and the cart can only refuse it, and
// no screen can print the 500 g the customer paid for. QA fault 5.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

const _id = '1d468147-0000-4000-8000-000000000002';

const _steps = [
  {
    'flow_code': 'delivery_platform',
    'code': 'delivered',
    'position': 90,
    'text_key': 'status.delivered',
    'kind': 'normal',
    'is_terminal': true,
  },
];

Map<String, dynamic> _order({Map<String, dynamic>? line}) => {
  'id': _id,
  'order_no': 1042,
  'derived_status': 'delivered',
  'placed_at': '2026-12-28T09:00:00Z',
  'total_payable': 2250,
  'payment_method': 'cash',
  'order_parts': [
    {
      'vendor_id': 'v1',
      'flow_code': 'delivery_platform',
      'status_code': 'delivered',
      'items_total': 2250,
      'order_items': [
        line ??
            {
              'variant_id': 'var-rice',
              'quantity': 1,
              'unit_price': 2250,
              'line_total': 2250,
              'ordered_grams': 500,
              'options': [
                {'id': 'wo-500'},
              ],
            },
      ],
    },
  ],
};

List<ReorderLine> _linesOf(Map<String, dynamic> row) =>
    OrdersMapper.ordersData([row], _steps).pastOrders.single.lines;

void main() {
  test('a weighed line comes back with the grams it was bought at', () {
    final line = _linesOf(_order()).single;
    expect(line.orderedGrams, 500);
    expect(line.optionIds, ['wo-500']);
    expect(line.unitPricePiasters, 2250);
  });

  test('a line sold by the piece comes back with no grams', () {
    final line = _linesOf(
      _order(
        line: const {
          'variant_id': 'var-tea',
          'quantity': 2,
          'unit_price': 1500,
          'line_total': 3000,
          'options': <Map<String, dynamic>>[],
        },
      ),
    ).single;
    expect(line.orderedGrams, isNull);
  });

  test('the order read asks for ordered_grams', () {
    // the mapper can only carry what the select returns: this is the string
    // that decides it, and it is private, so the source is the assertion
    final source = File(
      'lib/src/data/supabase_orders_gateway.dart',
    ).readAsStringSync();
    expect(source, contains('ordered_grams'));
  });
}
