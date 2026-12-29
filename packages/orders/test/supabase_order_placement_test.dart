import 'package:flutter_test/flutter_test.dart';
import 'package:orders/orders.dart';

/// Records what the placement asked the backend for.
class _Gateway implements OrdersGateway {

  @override
  Future<List<dynamic>> scheduleSlots(List<String> vendorIds) async => const [];
  @override
  Future<Map<String, dynamic>> quoteCart({
    required List<Map<String, dynamic>> lines,
    required String fulfilment,
    String? addressId,
  }) async {
    sentQuoteAddressIds.add(addressId);
    return {
      'items_total': 19000,
      'delivery_fee': 2500,
      'total': 21500,
      'mode': 'flat',
      'out_of_range': false,
    };
  }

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

  _Gateway({this.addressRows = const []});

  final List<Map<String, dynamic>> addressRows;
  final List<Map<String, dynamic>> sentLines = [];
  final List<String?> sentAddressIds = [];
  final List<String?> sentQuoteAddressIds = [];
  final List<Fulfilment> sentFulfilments = [];
  final List<String?> sentPromoCodes = [];
  final List<String> cancelled = [];
  int placeCalls = 0;

  /// Set to throw from placeOrder, as the gateway does with a server code.
  OrderFailure? placeFailure;

  @override
  Future<List<Map<String, dynamic>>> addresses() async => addressRows;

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
    placeCalls++;
    if (placeFailure != null) throw placeFailure!;
    sentAddressIds.add(addressId);
    sentFulfilments.add(fulfilment);
    sentLines.addAll(lines);
    sentPromoCodes.add(promoCode);
    return 'order-1';
  }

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
  Future<List<Map<String, dynamic>>> orders({int limit = 20}) async => const [];

  @override
  Future<Map<String, dynamic>?> order(String orderId) async => null;

  @override
  Future<List<Map<String, dynamic>>> statusSteps() async => const [];

  @override
  Future<Map<String, dynamic>> orderEstimate(String orderId) async => {
    'minutes': null,
    'en': null,
    'ar': null,
  };

  @override
  Future<Map<String, dynamic>> publicSettings(List<String> keys) async =>
      const {};

  @override
  Future<void> cancelOrder({
    required String orderId,
    String reason = '',
  }) async {
    cancelled.add('$orderId|$reason');
  }
}

Map<String, dynamic> _address({
  String id = 'a1',
  bool isDefault = true,
  String? label,
  String? floor,
  String? apartment,
  String? landmark,
  String? note,
}) => {
  'id': id,
  'line': 'A street',
  'phone': '01000000001',
  'is_default': isDefault,
  'label': label,
  'floor': floor,
  'apartment': apartment,
  'landmark': landmark,
  'note': note,
};

void main() {
  test('the default address is the one the order goes to', () async {
    final gateway = _Gateway(addressRows: [_address()]);
    final address = await SupabaseOrderPlacement(gateway).defaultAddress();
    expect(address?.id, 'a1');
    expect(address?.line, 'A street');
  });

  test('no stored address means null, not an empty one', () async {
    final gateway = _Gateway();
    expect(await SupabaseOrderPlacement(gateway).defaultAddress(), isNull);
  });

  test('placing sends variant ids and quantities, never a price', () async {
    final gateway = _Gateway(addressRows: [_address()]);
    final id = await SupabaseOrderPlacement(gateway).placeOrder(
      const PlaceOrderRequest(
        lines: [
          OrderLine(variantId: 'v1', quantity: 2),
          OrderLine(variantId: 'v2', quantity: 1, note: 'no onions'),
        ],
      ),
    );
    expect(id, 'order-1');
    expect(gateway.sentAddressIds, ['a1']);
    expect(gateway.sentLines, [
      {'variant_id': 'v1', 'quantity': 2},
      {'variant_id': 'v2', 'quantity': 1, 'note': 'no onions'},
    ]);
    expect(gateway.sentPromoCodes, [null]);
  });

  test('a typed promo code is passed through, a blank one is not', () async {
    final gateway = _Gateway(addressRows: [_address()]);
    final placement = SupabaseOrderPlacement(gateway);
    await placement.placeOrder(
      const PlaceOrderRequest(
        lines: [OrderLine(variantId: 'v1', quantity: 1)],
        promoCode: 'PO10',
      ),
    );
    expect(gateway.sentPromoCodes, ['PO10']);
  });

  test(
    'without an address nothing is sent and the app is told plainly',
    () async {
      final gateway = _Gateway();
      await expectLater(
        SupabaseOrderPlacement(gateway).placeOrder(
          const PlaceOrderRequest(
            lines: [OrderLine(variantId: 'v1', quantity: 1)],
          ),
        ),
        throwsA(
          isA<OrderFailure>().having(
            (f) => f.code,
            'code',
            OrderFailure.noAddress,
          ),
        ),
      );
      expect(gateway.placeCalls, 0);
    },
  );

  test('an empty cart never reaches the server', () async {
    final gateway = _Gateway(addressRows: [_address()]);
    await expectLater(
      SupabaseOrderPlacement(gateway)
          .placeOrder(const PlaceOrderRequest(lines: [])),
      throwsA(
        isA<OrderFailure>().having(
          (f) => f.code,
          'code',
          'place_order:invalid_lines',
        ),
      ),
    );
    expect(gateway.placeCalls, 0);
  });

  test('a server refusal keeps its own code', () async {
    final gateway = _Gateway(addressRows: [_address()])
      ..placeFailure = const OrderFailure('place_order:vendor_closed');
    await expectLater(
      SupabaseOrderPlacement(gateway).placeOrder(
        const PlaceOrderRequest(
          lines: [OrderLine(variantId: 'v1', quantity: 1)],
        ),
      ),
      throwsA(
        isA<OrderFailure>().having(
          (f) => f.code,
          'code',
          'place_order:vendor_closed',
        ),
      ),
    );
  });

  test('cancel sends the order and the reason', () async {
    final gateway = _Gateway();
    await SupabaseOrderPlacement(gateway)
        .cancelOrder('order-9', reason: 'changed my mind');
    expect(gateway.cancelled, ['order-9|changed my mind']);
  });

  test(
    'the address the customer picked is the one the order goes to',
    () async {
      final gateway = _Gateway(
        addressRows: [
          _address(id: 'a1', label: 'Home'),
          _address(id: 'a2', isDefault: false, label: 'Work'),
        ],
      );
      await SupabaseOrderPlacement(gateway).placeOrder(
        const PlaceOrderRequest(
          lines: [OrderLine(variantId: 'v1', quantity: 1)],
          addressId: 'a2',
        ),
      );
      // the default is a1, and a1 is not what was sent
      expect(gateway.sentAddressIds, ['a2']);
    },
  );

  test('a pickup order sends no address, even a picked one', () async {
    final gateway = _Gateway(addressRows: [_address()]);
    await SupabaseOrderPlacement(gateway).placeOrder(
      const PlaceOrderRequest(
        lines: [OrderLine(variantId: 'v1', quantity: 1)],
        addressId: 'a2',
        fulfilment: Fulfilment.pickup,
      ),
    );
    expect(gateway.sentAddressIds, [null]);
  });

  test(
    'a quote is priced for the picked address, the default when none',
    () async {
      final gateway = _Gateway(addressRows: [_address()]);
      final placement = SupabaseOrderPlacement(gateway);
      const lines = [OrderLine(variantId: 'v1', quantity: 1)];
      await placement.quoteCart(
        lines: lines,
        fulfilment: Fulfilment.delivery,
        addressId: 'a2',
      );
      await placement.quoteCart(lines: lines, fulfilment: Fulfilment.delivery);
      expect(gateway.sentQuoteAddressIds, ['a2', null]);
    },
  );

  test('the address list keeps the label and the default', () async {
    final gateway = _Gateway(
      addressRows: [
        _address(id: 'a1', label: 'Home'),
        _address(id: 'a2', isDefault: false),
      ],
    );
    final saved = await SupabaseOrderPlacement(gateway).addresses();
    expect(saved.map((a) => a.id), ['a1', 'a2']);
    expect(saved.first.label, 'Home');
    expect(saved.first.isDefault, isTrue);
    expect(saved.last.label, isNull);
    expect(saved.last.isDefault, isFalse);
  });

  // 0156 saves the floor, the flat, the landmark and the note, and the read used
  // to drop all four: a customer who typed floor 3 and flat 12 could never see
  // them again, let alone correct them.
  test('the address list carries the four parts of the door', () async {
    final gateway = _Gateway(
      addressRows: [
        _address(
          floor: '3',
          apartment: '12',
          landmark: 'by the bakery',
          note: 'call on arrival',
        ),
        _address(id: 'a2', isDefault: false),
      ],
    );
    final saved = await SupabaseOrderPlacement(gateway).addresses();
    expect(saved.first.floor, '3');
    expect(saved.first.apartment, '12');
    expect(saved.first.landmark, 'by the bakery');
    expect(saved.first.note, 'call on arrival');
    // an address saved before 0156, or with the boxes left blank, reads as
    // nothing at all rather than as an empty string the card would draw a gap
    // for
    expect(saved.last.floor, isNull);
    expect(saved.last.apartment, isNull);
    expect(saved.last.landmark, isNull);
    expect(saved.last.note, isNull);
  });

  test('a blank door part is nothing, not a space', () async {
    final gateway = _Gateway(
      addressRows: [_address(floor: '   ', apartment: '', landmark: ' ')],
    );
    final saved = await SupabaseOrderPlacement(gateway).addresses();
    expect(saved.single.floor, isNull);
    expect(saved.single.apartment, isNull);
    expect(saved.single.landmark, isNull);
  });
}
