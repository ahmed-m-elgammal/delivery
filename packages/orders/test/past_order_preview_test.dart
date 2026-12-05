import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:test_harness/test_harness.dart';

/// Frames for Ali (Telegram 61983027) at 390 in both languages: the past
/// order card on an order that cannot be repeated, and on one that can.
void main() {
  setUpAll(loadBrandFonts);

  PastOrderSummary pastOrder({List<ReorderLine> lines = const []}) =>
      PastOrderSummary(
        vendorNameEn: 'Rokna Cafe',
        vendorNameAr: 'ركنة كافيه',
        date: DateTime(2026, 12, 4),
        itemCount: 2,
        totalPiasters: 18000,
        lines: lines,
      );

  Future<void> frame(
    WidgetTester tester,
    Locale locale,
    String name,
    PastOrderSummary order,
  ) async {
    tester.view.physicalSize = const Size(1170, 1050);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: Scaffold(
          body: OrdersBody(
            repository: _OnePastOrder(order),
            onOrderAgain: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('past order, nothing to reorder, English', (tester) async {
    await frame(
      tester,
      const Locale('en'),
      'past_order_reason_en',
      pastOrder(),
    );
  });

  testWidgets('past order, nothing to reorder, Arabic', (tester) async {
    await frame(
      tester,
      const Locale('ar'),
      'past_order_reason_ar',
      pastOrder(),
    );
  });

  testWidgets('past order, reorderable, English', (tester) async {
    await frame(
      tester,
      const Locale('en'),
      'past_order_ready_en',
      pastOrder(
        lines: const [
          ReorderLine(vendorId: 'v1', variantId: 'x1', quantity: 2),
        ],
      ),
    );
  });

  testWidgets('past order, reorderable, Arabic', (tester) async {
    await frame(
      tester,
      const Locale('ar'),
      'past_order_ready_ar',
      pastOrder(
        lines: const [
          ReorderLine(vendorId: 'v1', variantId: 'x1', quantity: 2),
        ],
      ),
    );
  });
}

/// One past order and nothing else, so the card is the whole screen.
class _OnePastOrder implements OrdersRepository {
  _OnePastOrder(this.order);

  final PastOrderSummary order;
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  @override
  ValueListenable<int> get revision => _revision;

  @override
  Future<OrdersData> fetchOrders() async =>
      OrdersData(activeOrder: null, pastOrders: [order]);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw UnimplementedError('this fixture never places an order');

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() async {}
}
