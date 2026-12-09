
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:orders/orders_testing.dart';
import 'package:orders/src/presentation/widgets/part_tabs.dart';
import 'package:orders/src/presentation/widgets/part_timeline.dart';
import 'package:orders/src/presentation/widgets/tracking_part_card.dart';

import 'support/orders_wire_payloads.dart';

/// The customer's tracking screen on an order with two vendor parts.
///
/// The detail is built by `OrdersMapper.tracking` from the order row and the
/// status config a real database returned, so this is the screen the customer
/// sees for a two-vendor order, not a made-up model. Nothing else in the
/// orders suite has two parts: this file fails if the screen drops a part,
/// merges the timeline, or shows one vendor's steps for the whole order.
class _Fixed implements OrdersRepository {
  _Fixed(this.detail);

  final OrderTrackingDetail detail;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => detail;

  @override
  Future<void> cancelOrder() async {}

  @override
  Future<OrdersData> fetchOrders() async => const OrdersData(
    activeOrder: null,
    pastOrders: [],
  );

  @override
  ValueListenable<int> get revision => ValueNotifier(0);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw UnimplementedError();
}

OrderTrackingDetail _twoParts() => OrdersMapper.tracking(
  (jsonDecode(orderRowPayload) as Map).cast<String, dynamic>(),
  (jsonDecode(statusStepsPayload) as List).cast<Map<String, dynamic>>(),
  cancelWindowMin: 5,
);

Future<void> _pump(WidgetTester t, OrdersRepository repository) async {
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
      home: OrderTrackingScreen(repository: repository),
    ),
  );
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 500)),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(AppMotion.turnOffForTests);
  tearDownAll(AppMotion.turnOnForTests);

  testWidgets('both parts of the order are on the timeline', (t) async {
    final detail = _twoParts();
    expect(detail.parts, hasLength(2), reason: 'the row has two parts');

    await _pump(t, _Fixed(detail));

    final cards = t
        .widgetList<TrackingPartCard>(find.byType(TrackingPartCard))
        .toList();
    expect(cards, hasLength(2), reason: 'one card per vendor, not one order');
    expect(cards.map((c) => c.part.vendorNameEn), ['Nile Grill', 'Noor Market']);
    expect(cards.first.part.totalPiasters, 1000);
    expect(cards.last.part.totalPiasters, 5000);

    // the order's own line: two vendors, eleven items, 91.25 EGP
    expect(find.textContaining('2 vendors'), findsOneWidget);
    expect(find.textContaining('11 items'), findsWidgets);
    expect(find.textContaining('91.25'), findsWidgets);

    // both vendors are offered as parts, and the timeline follows the one
    // picked: the first part is out for delivery, the second still at ready
    final tabs = t.widget<PartTabs>(find.byType(PartTabs));
    expect(tabs.labels, ['Nile Grill', 'Noor Market']);
    expect(
      t.widget<PartTimeline>(find.byType(PartTimeline)).part.currentStep.code,
      'picked_up',
    );

    await t.tap(find.text('Noor Market').last);
    await t.pumpAndSettle();

    final shown = t.widget<PartTimeline>(find.byType(PartTimeline)).part;
    expect(shown.vendorNameEn, 'Noor Market');
    expect(shown.currentStep.code, 'ready');
    expect(shown.reachedAt('picked_up'), isNull);
  });
}
