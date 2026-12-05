import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

Map<String, dynamic> _step(
  String code, {
  required int position,
  String flow = 'delivery_platform',
  String kind = 'normal',
  bool terminal = false,
}) => {
  'flow_code': flow,
  'code': code,
  'position': position,
  'text_key': 'status.$code',
  'kind': kind,
  'is_terminal': terminal,
};

final _steps = [
  _step('placed', position: 10),
  _step('accepted', position: 20),
  _step('preparing', position: 30),
  _step('on_the_way', position: 60),
  _step('delivered', position: 70, terminal: true),
  _step('cancelled', position: 90, kind: 'cancel', terminal: true),
];

Map<String, dynamic> _order({
  required String id,
  String status = 'preparing',
  bool cancelled = false,
  String? cancelReason,
  int total = 36500,
  List<Map<String, dynamic>>? parts,
  List<Map<String, dynamic>> events = const [],
}) => {
  'id': id,
  'derived_status': status,
  'placed_at': '2026-12-04T09:00:00Z',
  'items_total': 34000,
  'delivery_fee_total': 2500,
  'total_payable': total,
  'payment_method': 'cash',
  'cancelled_at': cancelled ? '2026-12-04T09:02:00Z' : null,
  'cancel_reason': cancelReason,
  'order_parts': parts ?? [_part()],
  'order_events': events,
};

Map<String, dynamic> _part({
  String id = 'p1',
  String status = 'preparing',
  int itemsTotal = 34000,
  List<Map<String, dynamic>> events = const [],
}) => {
  'id': id,
  'vendor_id': 'v1',
  'flow_code': 'delivery_platform',
  'status_code': status,
  'items_total': itemsTotal,
  'prep_time_min': 20,
  'accepted_at': null,
  'cancellable_until': null,
  // PostgREST sends the whole vendor row, so the name is nested
  'vendors': {
    'name': {'ar': 'أبو طارق', 'en': 'Abu Tarek'},
  },
  'order_items': [
    {'quantity': 2, 'unit_price': 10000, 'line_total': 20000},
    {'quantity': 1, 'unit_price': 14000, 'line_total': 14000},
  ],
};

class _Gateway implements OrdersGateway {
  @override
  Future<Map<String, dynamic>> quoteCart({
    required List<Map<String, dynamic>> lines,
    required String fulfilment,
  }) async => {
    'items_total': 19000,
    'delivery_fee': 2500,
    'total': 21500,
    'mode': 'flat',
    'out_of_range': false,
  };

  @override
  Future<Map<String, dynamic>> profileStatus() async => {
    'name': true,
    'phone': true,
    'address': true,
    'complete': true,
  };

  @override
  Future<Map<String, dynamic>> saveProfile({
    String? name,
    String? phone,
  }) async => {'name': true, 'phone': true, 'address': false, 'complete': true};

  _Gateway({this.orderRows = const [], this.orderRow, this.steps = const []});

  final List<Map<String, dynamic>> orderRows;
  final Map<String, dynamic>? orderRow;
  final List<Map<String, dynamic>> steps;
  final List<String> readOrderIds = [];
  final List<List<Map<String, dynamic>>> sentLines = [];

  @override
  Future<String> addAddress({
    required String line,
    required String phone,
    required double latitude,
    required double longitude,
    String? label,
  }) async => 'new-address';

  @override
  Future<List<Map<String, dynamic>>> orders({int limit = 20}) async =>
      orderRows;

  @override
  Future<Map<String, dynamic>?> order(String orderId) async {
    readOrderIds.add(orderId);
    return orderRow;
  }

  @override
  Future<List<Map<String, dynamic>>> statusSteps() async => steps;

  @override
  Future<Map<String, dynamic>> publicSettings(List<String> keys) async =>
      const {'cancel_window_min': 5, 'help_whatsapp_number': '+201000000000'};

  @override
  Future<List<Map<String, dynamic>>> addresses() async => const [];

  @override
  Future<String> placeOrder({
    required String? addressId,
    required List<Map<String, dynamic>> lines,
    String? promoCode,
    Fulfilment fulfilment = Fulfilment.delivery,
  }) async {
    sentLines.add(lines);
    return 'f8000000-0000-4000-8000-000000000001';
  }

  @override
  Future<void> cancelOrder({
    required String orderId,
    String reason = '',
  }) async {}
}

class _Placement implements OrderPlacement {
  @override
  Future<ProfileStatus> profileStatus() async => const ProfileStatus(
    name: true,
    phone: true,
    address: true,
    complete: true,
  );

  @override
  Future<ProfileStatus> saveProfile({String? name, String? phone}) async =>
      const ProfileStatus(
        name: true,
        phone: true,
        address: false,
        complete: true,
      );

  _Placement(this._gateway);

  final _Gateway _gateway;
  final List<PlaceOrderRequest> requests = [];
  final List<String> cancelled = [];

  @override
  Future<CustomerAddress> addAddress({
    required String line,
    required String phone,
    required double latitude,
    required double longitude,
    String? label,
  }) async => CustomerAddress(id: 'new-address', line: line, phone: phone);

  @override
  Future<CustomerAddress?> defaultAddress() async =>
      const CustomerAddress(id: 'a1', line: 'A street', phone: '01000000001');

  @override
  Future<String> placeOrder(PlaceOrderRequest request) async {
    requests.add(request);
    return _gateway.placeOrder(
      addressId: 'a1',
      lines: [for (final line in request.lines) line.toJson()],
      promoCode: request.promoCode,
    );
  }

  @override
  Future<void> cancelOrder(String orderId, {String reason = ''}) async {
    cancelled.add(orderId);
  }
}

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
