import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// The tracking screen's money card: cash at the door.
///
/// Every amount it draws is the server's, and which shape it draws is a money
/// decision: one bag to pay for at the door, a pickup at the branch, or a plain
/// total row when no single rider collects the whole order.
class _FixedRepository extends InMemoryOrdersRepository {
  _FixedRepository(this.detail);

  final OrderTrackingDetail? detail;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;
}

OrderPartTracking _part({
  String name = 'Nile Grill',
  String flowCode = 'delivery_platform',
  List<String> codes = const ['placed', 'accepted', 'preparing'],
  OrderPartRefusal? refusal,
}) => OrderPartTracking(
  refusal: refusal,
  vendorNameEn: name,
  vendorNameAr: 'مشويات النيل',
  itemCount: 3,
  totalPiasters: 1000,
  flow: deliveryFlow,
  flowCode: flowCode,
  acceptedAt: codes.contains('accepted') ? DateTime(2025, 12, 3, 20, 1) : null,
  events: [
    for (var i = 0; i < codes.length; i++)
      OrderStepEvent(
        code: codes[i],
        at: DateTime(2025, 12, 3, 20).add(Duration(minutes: i)),
      ),
  ],
);

OrderTrackingDetail _detail({
  int items = 23500,
  int delivery = 1500,
  int discount = 1000,
  int total = 24000,
  String? paymentMethod = 'cash',
  String flowCode = 'delivery_platform',
  List<String> codes = const ['placed', 'accepted', 'preparing'],
  List<OrderPartTracking>? parts,
}) => OrderTrackingDetail(
  displayId: '1042',
  vendorCount: parts?.length ?? 1,
  itemCount: 3,
  totalPiasters: total,
  itemsTotalPiasters: items,
  deliveryFeePiasters: delivery,
  discountPiasters: discount,
  paymentMethod: paymentMethod,
  parts: parts ?? [_part(flowCode: flowCode, codes: codes)],
  cancelWindowMin: 5,
);

Future<void> _pump(
  WidgetTester tester,
  OrderTrackingDetail detail, {
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        ...OrdersLocalizations.localizationsDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: OrdersLocalizations.supportedLocales,
      home: OrderTrackingScreen(repository: _FixedRepository(detail)),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 500)),
  );
  await tester.pumpAndSettle();
}

bool _chipSelected(WidgetTester tester, String label) =>
    tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label)).selected;

void main() {
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);

  testWidgets('the card names every line the server priced', (t) async {
    await _pump(t, _detail());

    expect(find.text('Cash at the door'), findsOneWidget);
    expect(find.text('Items'), findsOneWidget);
    expect(find.text('235 EGP'), findsOneWidget);
    expect(find.text('Delivery'), findsOneWidget);
    expect(find.text('15 EGP'), findsOneWidget);
    expect(find.text('Discount'), findsOneWidget);
    expect(find.text('10 EGP'), findsOneWidget);
    expect(find.text('240 EGP'), findsWidgets);
  });

  testWidgets('the total is the server total, never a sum of the lines', (
    t,
  ) async {
    // a read whose lines do not add up to its total: the card prints the total
    // the server will charge, and the chips are built from that same number
    await _pump(
      t,
      _detail(items: 10000, delivery: 1500, discount: 0, total: 13000),
    );

    expect(find.text('130 EGP'), findsWidgets);
    expect(find.text('115 EGP'), findsNothing);
    expect(find.text('Have 130 EGP ready.'), findsOneWidget);
  });

  testWidgets('the exact amount is offered first, and is the one chosen', (
    t,
  ) async {
    await _pump(t, _detail());

    expect(find.text('Exact'), findsOneWidget);
    expect(find.text('Have 240 EGP ready.'), findsOneWidget);
    expect(_chipSelected(t, 'Exact'), isTrue);
    expect(_chipSelected(t, '250'), isFalse);
  });

  testWidgets('picking a chip says which note to have ready', (t) async {
    await _pump(t, _detail());

    await t.tap(find.text('250'));
    await t.pumpAndSettle();

    expect(find.text('Have 250 EGP ready.'), findsOneWidget);
    expect(_chipSelected(t, '250'), isTrue);
    expect(_chipSelected(t, 'Exact'), isFalse);
  });

  testWidgets('nothing on the card names a figure coming back', (t) async {
    await _pump(t, _detail());

    await t.tap(find.text('300'));
    await t.pumpAndSettle();

    // the rider's float is not the app's to promise
    expect(find.textContaining('back'), findsNothing);
    expect(find.textContaining('change'), findsNothing);
  });

  testWidgets('a round total offers no chip that repeats the exact amount', (
    t,
  ) async {
    await _pump(
      t,
      _detail(items: 18500, delivery: 1500, discount: 0, total: 20000),
    );

    expect(find.text('Exact'), findsOneWidget);
    expect(find.text('250'), findsNothing);
    expect(find.text('300'), findsNothing);
  });

  testWidgets('two bags keep the plain total row', (t) async {
    // the money at the door is per part (0101), so an order total said as
    // "have this ready" is a number no rider will ask for
    await _pump(
      t,
      _detail(
        total: 26250,
        items: 24125,
        delivery: 2625,
        discount: 500,
        parts: [
          _part(name: 'Abu Tarek Restaurant', codes: const ['delivered']),
          _part(name: 'Zaghloul Market', codes: const ['on_the_way']),
        ],
      ),
    );

    expect(find.text('Cash at the door'), findsNothing);
    expect(find.text('Items and total'), findsOneWidget);
    expect(find.text('262.50 EGP'), findsWidgets);
  });

  testWidgets('one pickup part is not one bag at a door', (t) async {
    // one part, but nobody is bringing it: the gate needs both conditions
    expect(_detail(flowCode: 'pickup').oneBagAtTheDoor, isFalse);
    expect(_detail().oneBagAtTheDoor, isTrue);
  });

  testWidgets('a refused part stops the card instructing a number', (t) async {
    // the refusal row and the status event are two writes, and nothing on the
    // refusal path rewrites orders.total_payable: the moment a decision exists
    // the card must stop telling the customer what to hold
    await _pump(
      t,
      _detail(
        parts: [
          _part(
            codes: const ['placed', 'accepted', 'preparing', 'on_the_way'],
            refusal: const OrderPartRefusal(reasonCode: 'missing_item'),
          ),
        ],
      ),
    );

    expect(find.text('Cash at the door'), findsNothing);
    expect(find.text('Items and total'), findsOneWidget);
  });

  testWidgets('a pickup order is paid at the branch', (t) async {
    await _pump(t, _detail(flowCode: 'pickup'));

    expect(find.text('Cash at the branch'), findsOneWidget);
    expect(find.text('Pay when you collect your order'), findsOneWidget);
    expect(find.text('Cash at the door'), findsNothing);
    expect(find.text('Exact'), findsNothing);
  });

  testWidgets('an order paid another way keeps the plain total row', (t) async {
    // 0006 constrains payment_method to 'cash' today, so this row is not one the
    // database can store yet: the test exists so the guard is a live check
    // rather than dead code on the day a second method lands
    await _pump(t, _detail(paymentMethod: 'card'));

    expect(find.text('Cash at the door'), findsNothing);
    expect(find.text('Items and total'), findsOneWidget);
  });

  testWidgets('a pickup order paid another way keeps the plain total row', (
    t,
  ) async {
    // the payment method is answered before the flow is: a branch card that says
    // "pay when you collect" is true about where and wrong about how
    await _pump(t, _detail(flowCode: 'pickup', paymentMethod: 'card'));

    expect(find.text('Cash at the branch'), findsNothing);
    expect(find.text('Items and total'), findsOneWidget);
  });

  testWidgets('a finished order draws the plain total row', (t) async {
    await _pump(
      t,
      _detail(
        codes: const [
          'placed',
          'accepted',
          'preparing',
          'ready',
          'picked_up',
          'on_the_way',
          'delivered',
        ],
      ),
    );

    expect(find.text('Cash at the door'), findsNothing);
    expect(find.text('Items and total'), findsOneWidget);
  });

  testWidgets('a read with no breakdown still says the total and the cash', (
    t,
  ) async {
    await _pump(t, _detail(items: 0, delivery: 0, discount: 0, total: 24000));

    expect(find.text('Cash at the door'), findsOneWidget);
    expect(find.text('Items'), findsNothing);
    expect(find.text('240 EGP'), findsWidgets);
  });

  testWidgets('Arabic says it in Arabic, right to left', (t) async {
    await _pump(t, _detail(), locale: const Locale('ar'));

    expect(find.text('الكاش عند الباب'), findsOneWidget);
    expect(find.text('المنتجات'), findsOneWidget);
    expect(find.text('مظبوط'), findsOneWidget);
    expect(find.text('خلي 240 ج.م جاهزة.'), findsOneWidget);
    expect(
      Directionality.of(t.element(find.text('الكاش عند الباب'))),
      TextDirection.rtl,
    );
  });

  testWidgets('Arabic pickup says the branch, not the door', (t) async {
    await _pump(t, _detail(flowCode: 'pickup'), locale: const Locale('ar'));

    expect(find.text('كاش في الفرع'), findsOneWidget);
    expect(find.text('ادفع لما تستلم من الفرع'), findsOneWidget);
  });
}

// The guard fix was force-pushed as a head GitHub never checked: it created no
// check run, and a second, empty commit changed no paths, so ci.yml's paths
// filter had nothing to match either. This comment is the file change that lets
// CI run on the code that is actually up.
