import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The detail reached from the list: the card is tapped, the screen is pushed
/// over the bar, and the frame is the screen the rider lands on.
void main() {
  setUpAll(() async {
    await loadBrandFonts();
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  Future<void> frame(WidgetTester tester, Locale locale, String name) async {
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
          orders: FakeOrders([
            payload(
              [card(readyAt: '2026-12-05T09:48:00+00:00')],
              hasActivePart: true,
            ),
          ]),
          actions: FakeActions([card(status: 'picked_up')]),
          links: RiderOrderLinks(call: (_) {}),
          onSignOut: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(RiderOrderCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(RiderOrderScreen), findsOneWidget);
    await expectLater(
      find.byType(Scaffold).last,
      matchesGoldenFile('goldens/$name.png'),
    );
    await tester.pumpWidget(const SizedBox());
  }

  // The card's shipped look: with somewhere to go, it carries a chevron, and
  // in Arabic that chevron has to point the way the reader is going.
  Future<void> listFrame(WidgetTester tester, Locale locale, String name) async {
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
          orders: FakeOrders([
            payload([
              card(readyAt: '2026-12-05T09:48:00+00:00'),
              card(
                id: 'p2',
                number: 'MK-4822',
                status: 'on_the_way',
                readyAt: '2026-12-05T08:30:00+00:00',
              ),
            ], hasActivePart: true),
          ]),
          actions: FakeActions([card()]),
          links: RiderOrderLinks(call: (_) {}),
          onSignOut: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets(
    'list with a chevron, English',
    (t) => listFrame(t, const Locale('en'), 'rider_home_chevron_en'),
  );
  testWidgets(
    'list with a chevron, Arabic',
    (t) => listFrame(t, const Locale('ar'), 'rider_home_chevron_ar'),
  );

  testWidgets(
    'detail pushed from the list, English',
    (t) => frame(t, const Locale('en'), 'rider_order_from_list_en'),
  );
  testWidgets(
    'detail pushed from the list, Arabic',
    (t) => frame(t, const Locale('ar'), 'rider_order_from_list_ar'),
  );
}
