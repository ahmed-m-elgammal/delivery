import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// Phone frames of the rider home in its states, English and Arabic.
void main() {
  setUpAll(() async {
    await loadBrandFonts();
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  Future<void> frame(
    WidgetTester tester,
    Locale locale,
    String name,
    RiderOrdersRepository orders, {
    VoidCallback? shop,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...RiderLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderHomeScreen(
          orders: orders,
          onSignOut: () {},
          onShopAsCustomer: shop,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
    await tester.pumpWidget(const SizedBox());
  }

  const en = Locale('en');
  const ar = Locale('ar');
  final list = payload([
    card(readyAt: '2026-12-05T09:48:00+00:00'),
    card(
      id: 'p2',
      number: 'MK-4822',
      status: 'on_the_way',
      readyAt: '2026-12-05T08:30:00+00:00',
      vendorAr: 'حلويات القاهرة',
      vendorEn: 'Cairo Sweets',
      cash: 4250,
    ),
    card(id: 'p3', number: 'MK-4823', status: 'picked_up', readyAt: null),
  ], hasActivePart: true);

  testWidgets(
    'list English',
    (t) => frame(t, en, 'rider_home_en', FakeOrders([list])),
  );
  testWidgets('list Arabic reads right to left', (t) async {
    await frame(t, ar, 'rider_home_ar', FakeOrders([list]));
  });

  // the way back to the customer app, where a rider orders food like anyone
  testWidgets(
    'list English with the way back to shopping',
    (t) => frame(t, en, 'rider_home_shop_en', FakeOrders([list]), shop: () {}),
  );
  testWidgets('list Arabic with the way back to shopping', (t) async {
    await frame(t, ar, 'rider_home_shop_ar', FakeOrders([list]), shop: () {});
  });

  // nothing to deliver: the way back is the only thing on the screen, so it is
  // the primary action rather than the quiet row above
  testWidgets(
    'nothing to deliver English, the way back to shopping is the primary '
    'action',
    (t) => frame(
      t,
      en,
      'rider_home_shop_empty_en',
      FakeOrders([payload([], hasActivePart: false)]),
      shop: () {},
    ),
  );
  testWidgets('nothing to deliver Arabic, the way back to shopping is the '
      'primary action', (t) async {
    await frame(
      t,
      ar,
      'rider_home_shop_empty_ar',
      FakeOrders([payload([], hasActivePart: false)]),
      shop: () {},
    );
  });
  testWidgets(
    'empty English',
    (t) => frame(
      t,
      en,
      'rider_home_empty_en',
      FakeOrders([payload([], hasActivePart: false)]),
    ),
  );
  testWidgets(
    'empty Arabic',
    (t) => frame(
      t,
      ar,
      'rider_home_empty_ar',
      FakeOrders([payload([], hasActivePart: false)]),
    ),
  );
  testWidgets(
    'error English',
    (t) => frame(t, en, 'rider_home_error_en', FakeOrders([Exception('x')])),
  );
  testWidgets(
    'error Arabic',
    (t) => frame(t, ar, 'rider_home_error_ar', FakeOrders([Exception('x')])),
  );
  testWidgets(
    'not a rider English',
    (t) => frame(
      t,
      en,
      'rider_home_notrider_en',
      FakeOrders([const NotARiderException()]),
    ),
  );
  testWidgets(
    'not a rider Arabic',
    (t) => frame(
      t,
      ar,
      'rider_home_notrider_ar',
      FakeOrders([const NotARiderException()]),
    ),
  );

  Future<void> staleFrame(
    WidgetTester tester,
    Locale locale,
    String name,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: const [
          ...RiderLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderHomeScreen(
          orders: FakeOrders([list, Exception('offline')]),
          onSignOut: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 31)); // the poll fails
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RiderStaleBanner), findsOneWidget);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets(
    'stale banner English',
    (t) => staleFrame(t, en, 'rider_home_stale_en'),
  );
  testWidgets(
    'stale banner Arabic',
    (t) => staleFrame(t, ar, 'rider_home_stale_ar'),
  );
}
