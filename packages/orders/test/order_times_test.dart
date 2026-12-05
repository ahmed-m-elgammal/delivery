import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

/// The row the gateway hands the mapper. PostgREST sends a `timestamptz`
/// column as an ISO instant with an offset: order af107049 was placed at
/// 07:24 in Cairo (UTC+2) on 5 Dec 2026 and the order screen read "5:24 AM".
const _placedAt = '2026-12-05T05:24:00+00:00';

/// The same moment, which is what a phone in Cairo shows as 07:24.
final _placedMoment = DateTime.utc(2026, 12, 5, 5, 24);

final _steps = [
  {
    'flow_code': 'delivery_platform',
    'code': 'placed',
    'position': 10,
    'text_key': 'status.placed',
    'kind': 'normal',
    'is_terminal': false,
  },
  {
    'flow_code': 'delivery_platform',
    'code': 'accepted',
    'position': 20,
    'text_key': 'status.accepted',
    'kind': 'normal',
    'is_terminal': false,
  },
];

Map<String, dynamic> _order() => {
  'id': 'af107049-0000-4000-8000-000000000001',
  'derived_status': 'placed',
  'placed_at': _placedAt,
  'items_total': 34000,
  'total_payable': 36500,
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
    {'part_id': 'p1', 'status_code': 'placed', 'at': _placedAt},
  ],
};

OrderTrackingDetail _tracking({int cancelWindowMin = 5}) =>
    OrdersMapper.tracking(_order(), _steps, cancelWindowMin: cancelWindowMin);

/// AppDateFormat prints whatever wall clock it is handed (core's
/// app_instant_test covers the printed string); these tests pin the value the
/// mapper hands it, and that the timeline and the history row hand over the
/// same one.
void main() {
  test('the timeline step carries the device wall clock', () {
    final at = _tracking().parts.single.reachedAt(OrderStepCodes.placed)!;
    expect(at.isUtc, isFalse);
    expect(at, _placedMoment.toLocal());
    expect(at.toUtc(), _placedMoment);
  });

  test('the history row reads the same clock as the timeline', () {
    final row = OrdersMapper.pastOrder(_order());
    final at = _tracking().parts.single.reachedAt(OrderStepCodes.placed)!;
    expect(row.date, at);
  });

  test('the cancel window counts from the placed clock', () {
    final detail = _tracking();
    final placedLocal = _placedMoment.toLocal();
    expect(detail.cancelDeadline, placedLocal.add(const Duration(minutes: 5)));
    expect(
      detail.cancelAvailable(placedLocal.add(const Duration(minutes: 1))),
      isTrue,
    );
    expect(
      detail.cancelAvailable(placedLocal.add(const Duration(minutes: 6))),
      isFalse,
    );
  });
}
