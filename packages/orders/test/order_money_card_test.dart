import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

/// The tracking screen's money card: cash at the door.
///
/// Every amount it draws is the server's, so these tests hand it a read and
/// check that the screen says back exactly what the read carried - the
/// breakdown, the total, the cash to have ready and the change back.
class _FixedRepository extends InMemoryOrdersRepository {
  _FixedRepository(this.detail);

  final OrderTrackingDetail? detail;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;
}

OrderPartTracking _part(List<String> codes) => OrderPartTracking(
  vendorNameEn: 'Nile Grill',
  vendorNameAr: 'مشويات النيل',
  itemCount: 3,
  totalPiasters: 1000,
  flow: deliveryFlow,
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
  List<String> codes = const ['placed', 'accepted', 'preparing'],
}) => OrderTrackingDetail(
  displayId: '1042',
  vendorCount: 1,
  itemCount: 3,
  totalPiasters: total,
  itemsTotalPiasters: items,
  deliveryFeePiasters: delivery,
  discountPiasters: discount,
  paymentMethod: paymentMethod,
  parts: [_part(codes)],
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
    // the amount in bare, like the checkout summary card: the label says it is
    // money taken off, and a leading minus lands in the wrong place in Arabic
    expect(find.text('10 EGP'), findsOneWidget);
    expect(find.text('240 EGP'), findsWidgets);
  });

  testWidgets('the total is the server total, never a sum of the lines', (
    t,
  ) async {
    // a read whose lines do not add up to its total: the card must still print
    // the total the server will charge, not its own arithmetic
    await _pump(
      t,
      _detail(items: 10000, delivery: 1500, discount: 0, total: 13000),
    );

    expect(find.text('130 EGP'), findsWidgets);
    expect(find.text('115 EGP'), findsNothing);
  });

  testWidgets('the exact amount is offered first, and says nothing comes back', (
    t,
  ) async {
    await _pump(t, _detail());

    expect(find.text('Exact'), findsOneWidget);
    expect(find.text('Have 240 EGP ready, exact.'), findsOneWidget);
  });

  testWidgets('picking a chip says how much comes back', (t) async {
    await _pump(t, _detail());

    // the next fifty above 240 is 250, and ten comes back
    await t.tap(find.text('250'));
    await t.pumpAndSettle();

    expect(
      find.text('Have 250 EGP ready. You get 10 EGP back.'),
      findsOneWidget,
    );
  });

  testWidgets('a round total offers no chip that gives back nothing', (
    t,
  ) async {
    await _pump(
      t,
      _detail(items: 18500, delivery: 1500, discount: 0, total: 20000),
    );

    expect(find.text('Exact'), findsOneWidget);
    // 200 is already round: no 250 and no 300 chip beside it
    expect(find.text('250'), findsNothing);
    expect(find.text('300'), findsNothing);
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

    // nothing left to pay at a door: the total stays, the cash card goes
    expect(find.text('Cash at the door'), findsNothing);
    expect(find.text('Items and total'), findsOneWidget);
  });

  testWidgets('an order paid another way draws the plain total row', (
    t,
  ) async {
    await _pump(t, _detail(paymentMethod: 'card'));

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
    expect(find.text('خلي 240 ج.م مظبوطة.'), findsOneWidget);
    expect(
      Directionality.of(t.element(find.text('الكاش عند الباب'))),
      TextDirection.rtl,
    );
  });
}
