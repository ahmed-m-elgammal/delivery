import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

part 'supabase_orders_read_fakes.dart';

void main() {
  test('a moving order leads the list, finished ones follow', () {
    final data = OrdersMapper.ordersData([
      _order(id: 'b0000000-0000-4000-8000-000000000002'),
      _order(id: 'a0000000-0000-4000-8000-000000000001', status: 'delivered'),
    ], _steps);
    expect(data.activeOrder?.displayId, 'b0000000');
    expect(data.pastOrders, hasLength(1));
    expect(data.pastOrders.first.statusCode, 'delivered');
  });

  test('a past order keeps its vendor name and its lines from the wire shape', () {
    final data = OrdersMapper.ordersData([
      _order(id: 'e0000000-0000-4000-8000-000000000004', status: 'delivered'),
    ], _steps);
    final past = data.pastOrders.single;
    // the embed is the vendor row, so a name read from the row itself is empty
    expect(past.vendorNameEn, 'Abu Tarek');
    expect(past.vendorNameAr, 'أبو طارق');
    // these lines carry no variant id, so Order again has nothing to add
    expect(past.lines, isEmpty);
  });

  test('a past order from two vendors says how many, and keeps the order '
      'total rather than the first vendor\'s slice', () {
    final data = OrdersMapper.ordersData([
      _order(
        id: 'f0000000-0000-4000-8000-000000000006',
        status: 'delivered',
        parts: [
          _part(id: 'p1', itemsTotal: 20000),
          _part(
            id: 'p2',
            itemsTotal: 14000,
            vendorEn: 'Rokna Cafe',
            vendorAr: 'ركنة كافيه',
          ),
        ],
      ),
    ], _steps);
    final past = data.pastOrders.single;
    expect(past.vendorCount, 2);
    // the title still names the first vendor; the count is what stops the row
    // reading as if that one kitchen cooked and charged all of it
    expect(past.vendorNameEn, 'Abu Tarek');
    expect(past.totalPiasters, 36500);
  });

  test('a cancelled order counts as finished even mid flow', () {
    final data = OrdersMapper.ordersData([
      _order(id: 'c0000000-0000-4000-8000-000000000003', cancelled: true),
    ], _steps);
    expect(data.activeOrder, isNull);
    expect(data.pastOrders.single.statusCode, 'preparing');
  });

  test('a cancelled order carries the admin reason into the past order', () {
    final data = OrdersMapper.ordersData([
      _order(
        id: 'c0000000-0000-4000-8000-000000000004',
        status: 'cancelled',
        cancelled: true,
        cancelReason: 'customer called',
      ),
    ], _steps);
    expect(data.pastOrders.single.cancelReason, 'customer called');
  });

  test('a blank reason reads as null, so the card prints no empty line', () {
    final data = OrdersMapper.ordersData([
      _order(
        id: 'c0000000-0000-4000-8000-000000000005',
        status: 'cancelled',
        cancelled: true,
        cancelReason: '   ',
      ),
    ], _steps);
    expect(data.pastOrders.single.cancelReason, isNull);
  });

  test('the card shows the status code the backend set', () {
    final card = OrdersMapper.activeOrder(_order(id: 'd0000000-1'));
    expect(card.statusCode, 'preparing');
    expect(card.vendorCount, 1);
    expect(card.itemCount, 3);
    expect(card.totalPiasters, 36500);
  });

  test('the tracking read builds the flow and the events from the config', () {
    final detail = OrdersMapper.tracking(
      _order(
        id: 'e0000000-0000-4000-8000-000000000005',
        parts: [
          _part(
            events: const [
              {
                'status_code': 'placed',
                'part_id': 'p1',
                'at': '2026-12-04T09:00:00Z',
              },
              {
                'status_code': 'accepted',
                'part_id': 'p1',
                'at': '2026-12-04T09:01:00Z',
              },
            ],
          ),
        ],
        events: const [
          {
            'status_code': 'placed',
            'part_id': 'p1',
            'at': '2026-12-04T09:00:00Z',
          },
          {
            'status_code': 'accepted',
            'part_id': 'p1',
            'at': '2026-12-04T09:01:00Z',
          },
          {
            'status_code': 'placed',
            'part_id': 'other',
            'at': '2026-12-04T09:00:00Z',
          },
        ],
      ),
      _steps,
      cancelWindowMin: 5,
      helpWhatsappNumber: '+201000000000',
    );
    final part = detail.parts.single;
    expect(part.vendorNameEn, 'Abu Tarek');
    expect(part.vendorNameAr, 'أبو طارق');
    expect(part.flow.map((s) => s.code), [
      'placed',
      'accepted',
      'preparing',
      'on_the_way',
      'delivered',
      'cancelled',
    ]);
    expect(part.events.map((e) => e.code), ['placed', 'accepted']);
    expect(part.hasAccepted, isTrue);
    expect(part.currentStep.code, 'accepted');
    expect(detail.eta('en'), isNull);
    expect(detail.cancelWindowMin, 5);
  });

  test(
    'placing sends the lines the cart built, then reads the order back',
    () async {
      final gateway = _Gateway(
        orderRow: _order(
          id: 'f0000000-0000-4000-8000-000000000006',
          status: 'placed',
        ),
      );
      final placement = _Placement(gateway);
      final repo = SupabaseOrdersRepository(gateway, placement);
      final summary = await repo.placeOrder(
        const PlacedOrder(
          vendorCount: 1,
          itemCount: 3,
          totalPiasters: 36500,
          parts: [],
          lines: [OrderLine(variantId: 'v1', quantity: 2, note: 'no onions')],
          promoCode: 'PO10',
        ),
      );
      expect(placement.requests.single.lines.single.variantId, 'v1');
      expect(placement.requests.single.promoCode, 'PO10');
      expect(gateway.sentLines.single.single['variant_id'], 'v1');
      expect(gateway.readOrderIds, ['f8000000-0000-4000-8000-000000000001']);
      expect(summary.statusCode, 'placed');
      expect(repo.revision.value, 1);
    },
  );

  test('cancelling cancels the order that is still moving', () async {
    final gateway = _Gateway(
      orderRows: [
        _order(id: 'a1000000-0000-4000-8000-000000000007'),
        _order(id: 'a2000000-0000-4000-8000-000000000008', status: 'delivered'),
      ],
      steps: _steps,
    );
    final placement = _Placement(gateway);
    await SupabaseOrdersRepository(gateway, placement).cancelOrder();
    expect(placement.cancelled, ['a1000000-0000-4000-8000-000000000007']);
  });
}
