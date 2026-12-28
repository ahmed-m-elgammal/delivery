part of 'supabase_orders_read_test.dart';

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
  int? partsDelivered,
  // the order's own number (0134); null is a row from a backend that has none
  int? orderNo = 1042,
  List<Map<String, dynamic>>? parts,
  List<Map<String, dynamic>> events = const [],
}) => {
  'id': id,
  'order_no': ?orderNo,
  'derived_status': status,
  'parts_delivered': ?partsDelivered,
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
  String vendorEn = 'Abu Tarek',
  String vendorAr = 'أبو طارق',
  List<Map<String, dynamic>> events = const [],
  String? acceptedAt,
  // no default on purpose: a caller that does not mention auto builds a row
  // with no auto_confirm key, which is the shape of a read that could not say.
  // A test that needs a known shop passes false.
  bool? autoConfirm,
}) => {
  'id': id,
  'vendor_id': 'v1',
  'flow_code': 'delivery_platform',
  'status_code': status,
  'items_total': itemsTotal,
  'prep_time_min': 20,
  'accepted_at': acceptedAt,
  'cancellable_until': null,
  // PostgREST sends the whole vendor row, so the name is nested
  'vendors': {
    'name': {'ar': vendorAr, 'en': vendorEn},
    // omitted entirely when the caller passes null, which is the shape of a
    // read whose embed did not resolve
    'auto_confirm': ?autoConfirm,
  },
  'order_items': [
    {'quantity': 2, 'unit_price': 10000, 'line_total': 20000},
    {'quantity': 1, 'unit_price': 14000, 'line_total': 14000},
  ],
};

class _Gateway implements OrdersGateway {

  @override
  Future<List<dynamic>> scheduleSlots(List<String> vendorIds) async => const [];
  @override
  Future<Map<String, dynamic>> quoteCart({
    required List<Map<String, dynamic>> lines,
    required String fulfilment,
    String? addressId,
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

  /// What `order_estimate` answers. The default is the shape a backend with
  /// nothing to estimate sends: nulls, not zeros (0220).
  Map<String, dynamic> estimate = const {
    'minutes': null,
    'en': null,
    'ar': null,
  };

  /// Set to make the estimate read fail, as a backend without the function
  /// would (an older build), so the tracking read can be shown to survive it.
  Object? estimateFailure;

  final List<String> estimateOrderIds = [];

  @override
  Future<String> addAddress({
    required String line,
    required String phone,
    double? latitude,
    double? longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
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
  Future<Map<String, dynamic>> orderEstimate(String orderId) async {
    estimateOrderIds.add(orderId);
    final failure = estimateFailure;
    if (failure != null) throw failure;
    return estimate;
  }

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
    String? idempotencyKey,
    String? note,
    DateTime? scheduledFor,
    int? expectedTotalPiasters,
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
    double? latitude,
    double? longitude,
    String? label,
    String? floor,
    String? apartment,
    String? landmark,
    String? note,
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
      idempotencyKey: request.idempotencyKey,
    );
  }

  @override
  Future<void> cancelOrder(String orderId, {String reason = ''}) async {
    cancelled.add(orderId);
  }
}
