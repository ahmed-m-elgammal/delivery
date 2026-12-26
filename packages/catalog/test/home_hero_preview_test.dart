import 'dart:async';

import 'package:catalog/catalog.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:catalog/src/presentation/widgets/vendor_kind_cards.dart';
import 'package:flutter/foundation.dart';
import 'package:orders/orders_testing.dart';
import 'package:orders/orders.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

/// Home hero previews (tasks 5.1) for a returning and a new customer,
/// both languages, phone and tablet.
/// These PNGs are the screenshots sent to Ali for review
/// (screen-per-PR rule, Telegram 52201666), so they must render real
/// fonts and the real brand theme.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    // tablet previews pass 2502 px wide (834 logical, Ali 52780749)
    required FakeCustomer customer,
    required OrdersRepository orders,
    Size size = const Size(1170, 2532),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    // runAsync so the header mark PNG decodes with real I/O before the
    // capture
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: brandTestTheme(),
          localizationsDelegates: const [
            ...CatalogLocalizations.localizationsDelegates,
            ...OrdersLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: CatalogLocalizations.supportedLocales,
          home: HomeScreen(
            repository: FakeCatalogRepository(customer: customer),
            ordersRepository: orders,
          ),
        ),
      );
      await precacheImage(
        const AssetImage(
          'assets/brand/marketak_icon.png',
          package: 'shared_ui',
        ),
        tester.element(find.byType(Navigator)),
      );
      // The standard demo has the two vendor kinds. Decode their bundled
      // badges at this view's DPR before capturing the row.
      for (final code in ['restaurant', 'market']) {
        await precacheImage(
          AssetImage('assets/kinds/$code.png', package: 'shared_ui'),
          tester.element(find.byType(Navigator)),
        );
      }
      // fixture repository resolves after AppDuration.medium
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    final strip = find.byType(VendorKindCards);
    final first = find
        .descendant(of: strip, matching: find.byType(VendorKindBadge))
        .first;
    final image = tester.getRect(first);
    final rtl = locale.languageCode == 'ar';
    // the badge holds the card's leading edge in either direction
    final card = tester.getRect(
      find.descendant(of: strip, matching: find.byType(AppCard)).first,
    );
    final leading = rtl ? image.right > card.center.dx : image.left < card.center.dx;
    expect(leading, isTrue);
    expect(
      find.descendant(of: strip, matching: find.byType(AppCard)),
      findsNWidgets(2),
    );
    final l10n = CatalogLocalizations.of(tester.element(strip));
    for (final subtitle in [
      l10n.kindRestaurantsSubtitle,
      l10n.kindMarketSubtitle,
    ]) {
      expect(
        find.descendant(of: strip, matching: find.text(subtitle)),
        findsOneWidget,
      );
    }
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
    // the pending preview holds a read that never answers, and the extras bound
    // that wait at eight seconds: let the bound fire so the test does not end
    // with a timer still pending
    await tester.pump(const Duration(seconds: 9));
    await tester.pump();
  }

  const tablet = Size(2502, 2532);

  // The orders each preview passes have to match the customer it draws: the
  // hero is chosen from them, so a preview that hands every scenario the live
  // fixture paints a newcomer with an order on its way.
  //
  // newcomer: nothing ordered, so the hero is the promo. returning: a delivered
  // order and nothing live, so the hero is the last-order card. live: a bag on
  // the way, so the hero is the active-order card.
  // pending: the orders read is still open when the frame is captured, so the
  // hero shows the slot it reserves. This is the state the reviewer measured -
  // the list used to sit 100 to 110 px higher here than a moment later - and it
  // is the one visual state of the feature that had no picture.
  final scenarios = <(FakeCustomer, String, OrdersRepository)>[
    (FakeCustomer.newcomer, 'newcomer', const NoOrders()),
    (FakeCustomer.returning, 'returning', const DeliveredOnce()),
    (FakeCustomer.live, 'live', InMemoryOrdersRepository()),
    (FakeCustomer.live, 'pending', const NeverAnswers()),
  ];

  for (final (customer, tag, orders) in scenarios) {
    for (final lang in ['en', 'ar']) {
      testWidgets('home hero $tag $lang', (tester) async {
        await preview(
          tester,
          Locale(lang),
          'home_hero_${tag}_$lang',
          customer: customer,
          orders: orders,
        );
      });
      testWidgets('home hero $tag $lang tablet', (tester) async {
        await preview(
          tester,
          Locale(lang),
          'home_hero_${tag}_tablet_$lang',
          customer: customer,
          orders: orders,
          size: tablet,
        );
      });
    }
  }
}

/// A customer who has ordered nothing: no live order, no history.
class NoOrders implements OrdersRepository {
  const NoOrders();

  @override
  Future<OrdersData> fetchOrders() async =>
      const OrdersData(activeOrder: null, pastOrders: []);

  @override
  ValueListenable<int> get revision => ValueNotifier<int>(0);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) async =>
      throw StateError('a preview does not place orders');

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() async {}
}

/// A returning customer: one delivered order and nothing live, which is the
/// state the last-order hero exists for.
class DeliveredOnce implements OrdersRepository {
  const DeliveredOnce();

  @override
  Future<OrdersData> fetchOrders() async => OrdersData(
    activeOrder: null,
    pastOrders: [
      PastOrderSummary(
        vendorNameEn: 'Abu Tarek',
        vendorNameAr: 'أبو طارق',
        date: DateTime(2025, 11, 12),
        itemCount: 2,
        totalPiasters: 9500,
      ),
    ],
  );

  @override
  ValueListenable<int> get revision => ValueNotifier<int>(0);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) async =>
      throw StateError('a preview does not place orders');

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() async {}
}

/// An orders read that never answers, for the preview of the reserved slot.
class NeverAnswers implements OrdersRepository {
  const NeverAnswers();

  @override
  Future<OrdersData> fetchOrders() => Completer<OrdersData>().future;

  @override
  ValueListenable<int> get revision => ValueNotifier<int>(0);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      Completer<ActiveOrderSummary>().future;

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() =>
      Completer<OrderTrackingDetail?>().future;

  @override
  Future<void> cancelOrder() => Completer<void>().future;
}
