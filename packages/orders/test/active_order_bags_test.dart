import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// 0162: the derived status is the earliest step among the bags still
/// running, so on a multi-vendor order it says nothing about a bag that has
/// already landed. The active card names the bags that arrived instead of
/// showing "Preparing" over a dinner that is half on the table.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> pumpOrders(
    WidgetTester tester, {
    required ActiveOrderSummary active,
    Locale locale = const Locale('en'),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...OrdersLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: OrdersLocalizations.supportedLocales,
        home: Scaffold(body: OrdersBody(repository: _OneActiveOrder(active))),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  ActiveOrderSummary active({
    required int vendorCount,
    int delivered = 0,
    int? arriving,
  }) => ActiveOrderSummary(
    displayId: '1042',
    statusCode: 'preparing',
    vendorCount: vendorCount,
    itemCount: 3,
    payment: PaymentMethod.cashOnDelivery,
    partsDelivered: delivered,
    bagsArriving: arriving ?? vendorCount,
  );

  testWidgets('one bag of two arrived says so under the meta line', (
    tester,
  ) async {
    await pumpOrders(tester, active: active(vendorCount: 2, delivered: 1));

    expect(find.text('1 of 2 bags arrived'), findsOneWidget);
  });

  // Western digits in both languages (Ali, 4 Dec), so the Arabic line is the
  // Arabic sentence around the same numerals.
  testWidgets('the count is translated, not concatenated', (tester) async {
    await pumpOrders(
      tester,
      active: active(vendorCount: 3, delivered: 2),
      locale: const Locale('ar'),
    );

    expect(find.text('وصل 2 من 3 شنطة'), findsOneWidget);
  });

  testWidgets('a cancelled bag is not counted among the bags to come', (
    tester,
  ) async {
    // three kitchens, one bag cancelled: "1 of 2", because only two bags will
    // ever arrive. vendorCount stays 3, since the order did come from three.
    await pumpOrders(
      tester,
      active: active(vendorCount: 3, delivered: 1, arriving: 2),
    );

    expect(find.text('1 of 2 bags arrived'), findsOneWidget);
  });

  testWidgets('nothing has arrived, so the line stays off', (tester) async {
    await pumpOrders(tester, active: active(vendorCount: 2));

    expect(find.byKey(const Key('active_order_bags_arrived')), findsNothing);
  });

  testWidgets('every bag arrived, so the line would only repeat the status', (
    tester,
  ) async {
    await pumpOrders(tester, active: active(vendorCount: 2, delivered: 2));

    expect(find.byKey(const Key('active_order_bags_arrived')), findsNothing);
  });

  testWidgets('a single-vendor order never shows a bag count', (tester) async {
    await pumpOrders(tester, active: active(vendorCount: 1));

    expect(find.byKey(const Key('active_order_bags_arrived')), findsNothing);
  });
}

/// One in-flight order and no history, so the active card is the only thing
/// on screen.
class _OneActiveOrder implements OrdersRepository {
  _OneActiveOrder(this.order);

  final ActiveOrderSummary order;
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  @override
  ValueListenable<int> get revision => _revision;

  @override
  Future<OrdersData> fetchOrders() async =>
      OrdersData(activeOrder: order, pastOrders: const []);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw UnimplementedError('this fixture never places an order');

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() async {}
}
