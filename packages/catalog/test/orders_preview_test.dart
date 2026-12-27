import 'package:catalog/catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:catalog/catalog_testing.dart';
import 'package:orders/orders_testing.dart';
import 'package:orders/orders.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:test_harness/test_harness.dart';

/// Full-content previews of the orders screen in both languages (phone
/// width, taller than a phone so the whole scrolled screen is visible),
/// rendered through the real tab shell so the bottom navigation shows
/// Orders selected like wireframe 6-orders. These PNGs are the
/// screenshots sent to Ali for review (screen-per-PR rule, Telegram
/// 52201666), so they must render real fonts and the real brand theme.
void main() {
  setUpAll(loadBrandFonts);

  Future<void> preview(
    WidgetTester tester,
    Locale locale,
    String name, {
    // tablet previews pass 2502 px wide (834 logical, Ali 52780749)
    Size size = const Size(1170, 3600),
  }) async {
    // taller than a phone so the full scrolled orders list fits one
    // capture
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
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
            repository: const FakeCatalogRepository(),
            ordersRepository: InMemoryOrdersRepository(),
            // the real app wires this; the preview must show the action
            onOrderAgain: (_, _) {},
          ),
        ),
      );
      await precacheGoldenImages(
        tester.element(find.byType(Navigator)),
        const [
          AssetImage(
            'assets/brand/marketak_icon.png',
            package: 'shared_ui',
          ),
        ],
      );
      // home fixtures resolve after AppDuration.medium
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      // switch to the orders tab and let its fixtures resolve
      final ordersTab = locale.languageCode == 'ar' ? 'الطلبات' : 'Orders';
      await tester.tap(find.text(ordersTab));
      // pump so the tab switch builds OrdersBody before its fixture
      // delay starts, and run the nav selection animation to the end
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('orders preview English', (tester) async {
    await preview(tester, const Locale('en'), 'orders_en');
  });

  testWidgets('orders preview Arabic', (tester) async {
    await preview(tester, const Locale('ar'), 'orders_ar');
  });

  Future<void> emptyPreview(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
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
            repository: const FakeCatalogRepository(),
            ordersRepository: _EmptyOrdersRepository(),
          ),
        ),
      );
      await precacheGoldenImages(
        tester.element(find.byType(Navigator)),
        const [
          AssetImage('assets/brand/marketak_icon.png', package: 'shared_ui'),
        ],
      );
      final tab = CatalogLocalizations.of(tester.element(find.byType(HomeScreen))).navOrders;
      await tester.tap(find.text(tab));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();
    });
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('orders empty state English', (tester) async {
    await emptyPreview(tester, const Locale('en'), 'orders_empty_en');
  });

  testWidgets('orders empty state Arabic', (tester) async {
    await emptyPreview(tester, const Locale('ar'), 'orders_empty_ar');
  });

  Future<void> guestPreview(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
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
            repository: const FakeCatalogRepository(),
            ordersRepository: InMemoryOrdersRepository(),
            isGuest: true,
            onSignIn: () {},
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
      final ordersTab = locale.languageCode == 'ar' ? 'الطلبات' : 'Orders';
      await tester.tap(find.text(ordersTab));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  // Ali 52467270: guests get a designed sign-in prompt, not a screen
  // of nothing.
  testWidgets('orders guest state English', (tester) async {
    await guestPreview(tester, const Locale('en'), 'orders_guest_en');
  });

  testWidgets('orders guest state Arabic', (tester) async {
    await guestPreview(tester, const Locale('ar'), 'orders_guest_ar');
  });
  testWidgets('orders preview English tablet', (tester) async {
    await preview(
      tester,
      const Locale('en'),
      'orders_tablet_en',
      size: const Size(2502, 3600),
    );
  });

  testWidgets('orders preview Arabic tablet', (tester) async {
    await preview(
      tester,
      const Locale('ar'),
      'orders_tablet_ar',
      size: const Size(2502, 3600),
    );
  });
}

/// Orders with nothing in them, for the empty-state previews.
class _EmptyOrdersRepository implements OrdersRepository {
  _EmptyOrdersRepository();

  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  @override
  ValueListenable<int> get revision => _revision;

  @override
  Future<OrdersData> fetchOrders() async =>
      const OrdersData(activeOrder: null, pastOrders: []);

  @override
  Future<ActiveOrderSummary> placeOrder(PlacedOrder order) =>
      throw UnimplementedError('empty-state fixture never places');

  @override
  Future<OrderTrackingDetail?> fetchActiveOrderTracking() async => null;

  @override
  Future<void> cancelOrder() async {}
}
