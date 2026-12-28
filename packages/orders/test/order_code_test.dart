// The number a customer reads out is the number everyone else uses.
//
// Ali's decision 71719460 (0134): the code is the order's own number, not a
// slice of its id, because support could not identify an order by the number a
// customer reads out. The app kept printing the uuid's first block, which no
// search matches - not the shop's card, not the admin orders list, not
// admin_orders_search - so every "my order" conversation started from the
// customer's phone number instead of their order number.
//
// Two rules are pinned here: the number the row carries is printed as the
// server prints it, and a row that carries no number still prints a code the
// search matches rather than a slice of the id.
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

const _id = '1d468147-0000-4000-8000-000000000001';

const _steps = [
  {
    'flow_code': 'delivery_platform',
    'code': 'placed',
    'position': 10,
    'text_key': 'status.placed',
    'kind': 'normal',
    'is_terminal': false,
  },
];

Map<String, dynamic> _order({int? orderNo, String status = 'preparing'}) => {
  'id': _id,
  'order_no': ?orderNo,
  'derived_status': status,
  'placed_at': '2026-12-28T09:00:00Z',
  'total_payable': 3000,
  'payment_method': 'cash',
  'order_parts': const [],
};

String? _codeOf({int? orderNo}) =>
    OrdersMapper.ordersData([_order(orderNo: orderNo)], _steps)
        .activeOrder
        ?.displayId;

void main() {
  test('the row number is printed the way order_code() prints it', () {
    expect(_codeOf(orderNo: 123), 'MK-000123');
  });

  test('a number past six digits keeps its length instead of being cut', () {
    // lpad truncates past the length it is given, so 0134 grows with the
    // number: MK-123456 here would be a wrong code on the order printing it
    expect(_codeOf(orderNo: 1234567), 'MK-1234567');
  });

  test('a row with no number prints the pre-0134 code the search still '
      'matches, not the uuid prefix that matched nothing', () {
    // order_code_legacy's body, which admin_orders_search still matches (0134)
    expect(_codeOf(), 'MK-1D4681');
  });

  test('a row with neither a number nor an id prints nothing, never a guess',
      () {
    expect(OrdersMapper.displayId(const {}), '');
  });

  testWidgets('the tracking screen prints the code the shop and support read',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: OrderTrackingScreen(
          repository: _OneOrder(
            OrderTrackingDetail(
              displayId: AppNumberFormat.orderCode(123),
              vendorCount: 1,
              itemCount: 1,
              totalPiasters: 3000,
              etaEn: 'About 25 min',
              etaAr: 'حوالي 25 دقيقة',
              cancelWindowMin: 5,
              parts: [
                OrderPartTracking(
                  vendorNameEn: 'Abu Tarek',
                  vendorNameAr: 'أبو طارق',
                  itemCount: 1,
                  totalPiasters: 3000,
                  flow: deliveryFlow,
                  acceptedAt: null,
                  events: [
                    OrderStepEvent(
                      code: 'placed',
                      at: DateTime(2026, 12, 28, 20, 0),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();

    // one string: the customer's screen, the shop's card and the admin list
    expect(find.textContaining('MK-000123'), findsOneWidget);
    expect(find.textContaining('1d468147'), findsNothing);
  });
}

class _OneOrder extends InMemoryOrdersRepository {
  _OneOrder(this.detail);

  final OrderTrackingDetail detail;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;
}
