import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

import 'order_tracking_test_support.dart';

/// The headline rule when an order has more than one bag (0217).
///
/// The rule: the headline names the bag still moving, and the refusal when
/// nothing is moving. The headline says what is happening now, and a refused bag
/// is already on its own card with its money line.

/// `deliveryFlow` predates 0212's step; the real flow has it after 'cancelled'.
final List<OrderStatusStep> refusedFlow = [
  ...deliveryFlow,
  const OrderStatusStep(
    code: 'refused',
    position: 9,
    textKey: 'status.refused',
    kind: OrderStepKind.cancel,
    isTerminal: true,
  ),
];

OrderPartTracking partWith(
  List<String> codes, {
  String vendorEn = 'V',
  String vendorAr = 'م',
  OrderPartRefusal? refusal,
}) {
  final at = DateTime(2025, 12, 3, 20);
  return OrderPartTracking(
    vendorNameEn: vendorEn,
    vendorNameAr: vendorAr,
    itemCount: 1,
    totalPiasters: 1000,
    flow: refusedFlow,
    refusal: refusal,
    events: [
      for (var i = 0; i < codes.length; i++)
        OrderStepEvent(code: codes[i], at: at.add(Duration(minutes: i))),
    ],
  );
}

const OrderPartRefusal refusedByCustomer = OrderPartRefusal(
  reasonCode: 'wrong_item',
  feePiasters: 2500,
  foodPiasters: 8000,
  payerFee: 'customer',
  payerFood: 'customer',
);

void main() {
  // The timeline's breathing dot never settles; the app turns motion off in
  // tests the same way its other screen tests do.
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);

  group('the headline names the bag still moving', () {
    test('one moving and one refused: the moving one leads', () {
      final detail = trackingDetail([
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up',
            'on_the_way', 'refused'],
            vendorEn: 'Refused', refusal: refusedByCustomer),
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up'],
            vendorEn: 'Moving'),
      ]);
      expect(detail.headlinePart.vendorNameEn, 'Moving');
      expect(detail.headlinePart.currentStep.code, 'picked_up');
      // the refused bag is still a refusal, and the screen names a bag
      expect(detail.refusedParts, hasLength(1));
      expect(detail.headlineNamesOneBag, isTrue);
    });

    test('among moving bags the least advanced one leads: it cannot go back', () {
      // The most advanced bag would make the line regress the moment it
      // arrives: the headline would drop to the other bag's step.
      final detail = trackingDetail([
        partWith(['placed', 'accepted'], vendorEn: 'Behind'),
        partWith(['placed', 'accepted', 'preparing', 'ready'], vendorEn: 'Ahead'),
      ]);
      expect(detail.headlinePart.vendorNameEn, 'Behind');
    });

    test('the line only ever moves forward as one bag advances', () {
      final at = DateTime(2025, 12, 3, 20);
      OrderPartTracking at_(
        List<String> codes,
        String vendor, {
        OrderPartRefusal? refusal,
      }) {
        return OrderPartTracking(
          vendorNameEn: vendor,
          vendorNameAr: vendor,
          itemCount: 1,
          totalPiasters: 1000,
          flow: refusedFlow,
          refusal: refusal,
          events: [
            for (var i = 0; i < codes.length; i++)
              OrderStepEvent(code: codes[i], at: at.add(Duration(minutes: i))),
          ],
        );
      }

      // bag A goes ahead of bag B, then arrives: the headline must not drop
      final ahead = trackingDetail([
        at_(['placed', 'accepted', 'preparing', 'ready', 'picked_up',
            'on_the_way'], 'A'),
        at_(['placed', 'accepted', 'preparing'], 'B'),
      ]);
      final after = trackingDetail([
        at_(['placed', 'accepted', 'preparing', 'ready', 'picked_up',
            'on_the_way', 'delivered'], 'A'),
        at_(['placed', 'accepted', 'preparing'], 'B'),
      ]);
      expect(ahead.headlinePart.currentPosition, 2);
      expect(after.headlinePart.currentPosition, 2);
      expect(after.headlinePart.vendorNameEn, 'B');
    });

    test('nothing moving: the refusal speaks', () {
      final detail = trackingDetail([
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up',
            'on_the_way', 'delivered'],
            vendorEn: 'Arrived'),
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up',
            'on_the_way', 'refused'],
            vendorEn: 'Refused', refusal: refusedByCustomer),
      ]);
      expect(detail.headlinePart.vendorNameEn, 'Refused');
      expect(detail.headlinePart.currentStep.code, 'refused');
    });

    test('two refused bags: refused, and the note names a vendor', () {
      final detail = trackingDetail([
        partWith(['placed', 'refused'], vendorEn: 'First', refusal: refusedByCustomer),
        partWith(['placed', 'refused'], vendorEn: 'Second', refusal: refusedByCustomer),
      ]);
      expect(detail.headlinePart.currentStep.code, 'refused');
      // both bags sit on the same step, so the parts "agree" - and the vendor is
      // then the only thing that says which food is not coming
      expect(detail.partsDisagree, isFalse);
      expect(detail.headlineNamesOneBag, isTrue);
    });

    test('an order that all arrived shows delivered', () {
      final detail = trackingDetail([
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up',
            'on_the_way', 'delivered']),
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up',
            'on_the_way', 'delivered']),
      ]);
      expect(detail.headlinePart.currentStep.code, 'delivered');
      expect(detail.headlineNamesOneBag, isFalse);
    });

    test('a single bag is never a disagreement', () {
      final one = trackingDetail([partWith(['placed', 'accepted'])]);
      expect(one.partsDisagree, isFalse);
      expect(one.headlineNamesOneBag, isFalse);
    });
  });

  group('the screen', () {
    Future<void> pump(WidgetTester t, OrderTrackingDetail detail) async {
      t.view.physicalSize = const Size(390, 1400);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            ...OrdersLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: OrdersLocalizations.supportedLocales,
          home: OrderTrackingScreen(repository: _Fixed(detail)),
        ),
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await t.pumpAndSettle();
    }

    testWidgets('names the bag the headline is about', (t) async {
      await pump(t, trackingDetail([
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up',
            'on_the_way', 'refused'],
            vendorEn: 'Refused One', refusal: refusedByCustomer),
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up'],
            vendorEn: 'Moving One'),
      ]));
      // the headline is the moving bag, not the refusal
      expect(find.byKey(const ValueKey('picked_up')), findsOneWidget);
      final note = t.widget<Text>(find.byKey(const Key('order_headline_bag')));
      expect(note.data, contains('Moving One'));
    });

    testWidgets('names a vendor when two bags were refused', (t) async {
      await pump(t, trackingDetail([
        partWith(['placed', 'refused'], vendorEn: 'First One', refusal: refusedByCustomer),
        partWith(['placed', 'refused'], vendorEn: 'Second One', refusal: refusedByCustomer),
      ]));
      final note = t.widget<Text>(find.byKey(const Key('order_headline_bag')));
      expect(note.data, contains('First One'));
    });

    testWidgets('says nothing extra when every bag is on the same step',
        (t) async {
      await pump(t, trackingDetail([
        partWith(['placed', 'accepted', 'preparing', 'ready']),
        partWith(['placed', 'accepted', 'preparing', 'ready']),
      ]));
      expect(find.byKey(const Key('order_headline_bag')), findsNothing);
    });
  });
}

class _Fixed implements OrdersRepository {
  _Fixed(this.detail);

  final OrderTrackingDetail detail;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;

  @override
  Future<void> cancelOrder() async {}

  @override
  Future<OrdersData> fetchOrders() async =>
      const OrdersData(activeOrder: null, pastOrders: []);

  @override
  ValueListenable<int> get revision => ValueNotifier(0);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw UnimplementedError();
}
