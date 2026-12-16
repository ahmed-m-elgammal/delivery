import 'package:flutter/foundation.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';

import 'order_tracking_test_support.dart';

/// The headline rule when an order's parts disagree (0217).
///
/// Picked deliberately: a refused part outranks a part that is still moving.
/// The old rule named the least-advanced part still moving, and a refused part
/// is stopped, so a bag on its way used to speak for the whole order while the
/// customer had been charged for the one nobody delivered.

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

  group('the headline when the parts disagree', () {
    test('a refused bag leads, whichever part it is in the list', () {
      final detail = trackingDetail([
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up'],
            vendorEn: 'Moving'),
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up',
            'on_the_way', 'refused'],
            vendorEn: 'Refused', refusal: refusedByCustomer),
      ]);
      expect(detail.headlinePart.vendorNameEn, 'Refused');
      expect(detail.headlinePart.currentStep.code, 'refused');
      expect(detail.partsDisagree, isTrue);
    });

    test('with no refusal the slowest part still moving still leads', () {
      final detail = trackingDetail([
        partWith(['placed', 'accepted', 'preparing', 'ready'], vendorEn: 'Far'),
        partWith(['placed', 'accepted'], vendorEn: 'Slow'),
        partWith(['placed', 'rejected'], vendorEn: 'Rejected'),
      ]);
      expect(detail.headlinePart.vendorNameEn, 'Slow');
    });

    test('two refused bags answer with the first in the part list, stably', () {
      final detail = trackingDetail([
        partWith(['placed', 'refused'], vendorEn: 'First', refusal: refusedByCustomer),
        partWith(['placed', 'refused'], vendorEn: 'Second', refusal: refusedByCustomer),
      ]);
      expect(detail.headlinePart.vendorNameEn, 'First');
      // same step, so nothing is being named at the expense of another part
      expect(detail.partsDisagree, isFalse);
    });

    test('a single bag is not a disagreement, and one step is one order', () {
      final one = trackingDetail([partWith(['placed', 'accepted'])]);
      expect(one.partsDisagree, isFalse);
      final same = trackingDetail([
        partWith(['placed', 'accepted']),
        partWith(['placed', 'accepted']),
      ]);
      expect(same.partsDisagree, isFalse);
    });
  });

  group('the screen', () {
    testWidgets('names the refused bag when the bags are on different steps',
        (t) async {
      t.view.physicalSize = const Size(390, 1400);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      final detail = trackingDetail([
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up'],
            vendorEn: 'Moving'),
        partWith(['placed', 'accepted', 'preparing', 'ready', 'picked_up',
            'on_the_way', 'refused'],
            vendorEn: 'Nile Grill', refusal: refusedByCustomer),
      ]);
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

      // the headline is the refused step, not the bag still moving
      expect(find.byKey(const ValueKey('refused')), findsOneWidget);
      // and the line under it says whose bag the headline is about
      final note = t.widget<Text>(find.byKey(const Key('order_headline_bag')));
      expect(note.data, contains('Nile Grill'));
    });

    testWidgets('says nothing extra when every bag is on the same step',
        (t) async {
      t.view.physicalSize = const Size(390, 1400);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      final detail = trackingDetail([
        partWith(['placed', 'accepted', 'preparing', 'ready']),
        partWith(['placed', 'accepted', 'preparing', 'ready']),
      ]);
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
