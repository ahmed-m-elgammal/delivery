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

  test('the card carries how many bags have landed', () {
    final card = OrdersMapper.activeOrder(
      _order(id: 'd0000000-2', partsDelivered: 1),
    );
    expect(card.partsDelivered, 1);
  });

  test('a row with no parts_delivered reads as nothing delivered', () {
    // The mapper tolerates the field being absent, so an old recorded row or a
    // hand-built map still maps. The query cannot: parts_delivered is in the
    // shared orders select, so the column must exist in production before this
    // app ships (0162 migrates first, the app follows).
    final card = OrdersMapper.activeOrder(_order(id: 'd0000000-3'));
    expect(card.partsDelivered, 0);
  });

  test('a cancelled bag is not one the card promises', () {
    // three bags, one of them cancelled: "1 of 2", never "1 of 3"
    final card = OrdersMapper.activeOrder(
      _order(
        id: 'd0000000-4',
        partsDelivered: 1,
        parts: [
          _part(id: 'p1', status: 'delivered'),
          _part(id: 'p2', status: 'preparing'),
          _part(id: 'p3', status: 'cancelled'),
        ],
      ),
      _steps,
    );
    expect(card.vendorCount, 3, reason: 'the order came from three kitchens');
    expect(card.bagsArriving, 2, reason: 'only two bags will ever arrive');
  });

  test('without the steps, every part counts as a bag', () {
    final card = OrdersMapper.activeOrder(
      _order(id: 'd0000000-5', parts: [_part(), _part(id: 'p2')]),
    );
    expect(card.bagsArriving, 2);
  });

  test('the tracking read builds the flow and the events from the config', () {
    final detail = OrdersMapper.tracking(
      _order(
        id: 'e0000000-0000-4000-8000-000000000005',
        parts: [
          _part(
            acceptedAt: '2026-12-04T09:01:00Z',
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

  test('the read carries who wrote an event, so a server acceptance does not '
      'close the cancel window', () {
    final detail = OrdersMapper.tracking(
      _order(
        id: 'e0000000-0000-4000-8000-000000000009',
        parts: [
          _part(
            // place_order wrote accepted_at for the part it accepted itself
            acceptedAt: '2026-12-04T09:00:01Z',
            events: const [
              {
                'status_code': 'placed',
                'part_id': 'p1',
                'at': '2026-12-04T09:00:00Z',
                'actor_role': 'system',
              },
              {
                'status_code': 'accepted',
                'part_id': 'p1',
                'at': '2026-12-04T09:00:01Z',
                'actor_role': 'system',
              },
            ],
          ),
        ],
        events: const [
          {
            'status_code': 'placed',
            'part_id': 'p1',
            'at': '2026-12-04T09:00:00Z',
            'actor_role': 'system',
          },
          {
            'status_code': 'accepted',
            'part_id': 'p1',
            'at': '2026-12-04T09:00:01Z',
            'actor_role': 'system',
          },
        ],
      ),
      _steps,
      cancelWindowMin: 5,
    );
    final part = detail.parts.single;
    expect(part.events.last.actorRole, 'system');
    expect(part.hasAccepted, isFalse,
        reason: 'place_order accepted this part, the vendor did not (0119)');
    // still inside the window: the server would cancel it (0120), so the
    // screen has to offer it
    final deadline = detail.cancelDeadline!;
    expect(
      detail.cancelAvailable(deadline.subtract(const Duration(minutes: 1))),
      isTrue,
    );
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

  test(
    'an empty read after placing leaves the total unknown, not the client''s',
    () async {
      // the order was created but the follow-up read came back empty. The
      // client's own total is what it asked for, not what the server created,
      // so it must not be handed to the screen as the order's total: the
      // success state says the total is being confirmed instead.
      final gateway = _Gateway();
      final repo = SupabaseOrdersRepository(gateway, _Placement(gateway));
      final summary = await repo.placeOrder(
        const PlacedOrder(
          vendorCount: 1,
          itemCount: 2,
          totalPiasters: 36500,
          parts: [],
          lines: [OrderLine(variantId: 'v1', quantity: 2)],
        ),
      );
      expect(summary.totalPiasters, isNull);
      expect(summary.displayId, isNotEmpty);
      expect(summary.itemCount, 2);
      expect(summary.vendorCount, 1);
      expect(summary.payment, PaymentMethod.cashOnDelivery);
    },
  );

  /// The tracking read over a fake gateway, which is where the estimate and
  /// the settings both come from.
  Future<OrderTrackingDetail?> readTracking(_Gateway gateway) =>
      SupabaseOrdersRepository(
        gateway,
        _Placement(gateway),
      ).fetchActiveOrderTracking();

  /// A gateway whose one active order is the id ending in [suffix].
  _Gateway gatewayWith(String suffix) {
    final id = 'a3000000-0000-4000-8000-0000000000$suffix';
    return _Gateway(
      orderRows: [_order(id: id)],
      steps: _steps,
      orderRow: _order(id: id),
    );
  }

  test('the tracking read carries the estimate the server rendered', () async {
    final gateway = gatewayWith('10')
      ..estimate = const {
        'minutes': 36,
        'en': 'About 36 min',
        'ar': 'حوالي 36 دقيقة',
      };
    final detail = await readTracking(gateway);
    // the server's sentence, printed as sent: the app never formats the number
    expect(detail!.eta('en'), 'About 36 min');
    expect(detail.eta('ar'), 'حوالي 36 دقيقة');
    expect(gateway.estimateOrderIds, ['a3000000-0000-4000-8000-000000000010']);
  });

  test('an estimate the server has nothing for draws no line at all', () async {
    final detail = await readTracking(gatewayWith('11'));
    expect(detail!.eta('en'), isNull);
    expect(detail.eta('ar'), isNull);
    expect(detail.parts, isNotEmpty);
  });

  test('an estimate that cannot be read leaves the read standing', () async {
    // swallowed for the customer, reported for us: a backend without the
    // migration and a broken one look the same from here
    final reported = <String>[];
    OrdersDiagnostics.reporter = (error, stack, reason) => reported.add(reason);
    addTearDown(() => OrdersDiagnostics.reporter = null);
    final gateway = gatewayWith('12')
      ..estimateFailure = StateError('no such function');
    final detail = await readTracking(gateway);
    expect(detail!.parts, isNotEmpty);
    expect(detail.eta('en'), isNull);
    expect(reported, ['order_estimate']);
  });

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
