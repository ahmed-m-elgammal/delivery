import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orders/orders.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// Ali 61983027: a past order that cannot go back in the cart says why where
/// the action is, and an action with nothing behind it is not drawn at all.
void main() {
  setUpAll(loadBrandFonts);

  PastOrderSummary pastOrder({
    List<ReorderLine> lines = const [],
    int vendorCount = 1,
  }) => PastOrderSummary(
    vendorNameEn: 'Rokna Cafe',
    vendorNameAr: 'ركنة كافيه',
    date: DateTime(2026, 12, 4),
    itemCount: 2,
    totalPiasters: 18000,
    vendorCount: vendorCount,
    lines: lines,
  );

  const line = ReorderLine(vendorId: 'v1', variantId: 'x1', quantity: 2);

  Future<void> pumpOrders(
    WidgetTester tester, {
    required PastOrderSummary order,
    required void Function(PastOrderSummary order)? onOrderAgain,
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
        home: Scaffold(
          body: OrdersBody(
            repository: _OnePastOrder(order),
            onOrderAgain: onOrderAgain,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('an order with no reorderable lines keeps the button off and '
      'says why beside it', (tester) async {
    await pumpOrders(tester, order: pastOrder(), onOrderAgain: (_) {});

    final l10n = lookupOrdersLocalizations(const Locale('en'));
    expect(find.byType(AppButton), findsOneWidget);
    expect(tester.widget<AppButton>(find.byType(AppButton)).onPressed, isNull);
    expect(find.text(l10n.orderAgainUnavailable), findsOneWidget);
  });

  testWidgets('an order with lines enables the button and drops the reason', (
    tester,
  ) async {
    PastOrderSummary? tapped;
    await pumpOrders(
      tester,
      order: pastOrder(lines: const [line]),
      onOrderAgain: (order) => tapped = order,
    );

    final l10n = lookupOrdersLocalizations(const Locale('en'));
    expect(find.text(l10n.orderAgainUnavailable), findsNothing);
    expect(
      tester.widget<AppButton>(find.byType(AppButton)).onPressed,
      isNotNull,
    );

    await tester.tap(find.byType(AppButton));
    await tester.pump();
    expect(tapped, isNotNull);
  });

  testWidgets('with no handler the action is not drawn', (tester) async {
    await pumpOrders(
      tester,
      order: pastOrder(lines: const [line]),
      onOrderAgain: null,
    );

    expect(find.byType(AppButton), findsNothing);
    expect(
      find.text(lookupOrdersLocalizations(const Locale('en')).orderAgain),
      findsNothing,
    );
  });

  testWidgets('an order from two kitchens says so beside the order total', (
    tester,
  ) async {
    // The defect this pins: the row named the first vendor and printed the
    // whole order total, so a two-vendor order read as that one kitchen's.
    await pumpOrders(
      tester,
      order: pastOrder(vendorCount: 2),
      onOrderAgain: (_) {},
    );

    expect(find.textContaining('2 vendors'), findsOneWidget);
    // the order's own total, not a per-vendor slice
    expect(find.textContaining('180'), findsOneWidget);
  });

  testWidgets('an order from one kitchen prints no vendor count', (
    tester,
  ) async {
    await pumpOrders(tester, order: pastOrder(), onOrderAgain: (_) {});

    expect(find.textContaining('vendor'), findsNothing);
  });

  testWidgets('the vendor count is Arabic in Arabic', (tester) async {
    await pumpOrders(
      tester,
      order: pastOrder(vendorCount: 2),
      onOrderAgain: (_) {},
      locale: const Locale('ar'),
    );

    // Arabic counts two as a dual: متجرين, not "2 متجر"
    expect(find.textContaining('متجرين'), findsOneWidget);
  });

  testWidgets('the reason is Arabic in Arabic', (tester) async {
    await pumpOrders(
      tester,
      order: pastOrder(),
      onOrderAgain: (_) {},
      locale: const Locale('ar'),
    );

    expect(
      find.text(
        lookupOrdersLocalizations(const Locale('ar')).orderAgainUnavailable,
      ),
      findsOneWidget,
    );
  });
}

/// One past order and nothing else, so the card is the only thing on screen.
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
