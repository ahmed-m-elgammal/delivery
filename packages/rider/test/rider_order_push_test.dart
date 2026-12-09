import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The detail reached from the list: the card carries a chevron because it
/// opens something, the card is tapped, and the screen is pushed over the bar.
///
/// The two frames this file used to hold (the list with its chevron, and the
/// detail pushed from it) were the rider home and the order screen again, which
/// rider_home_preview_test and rider_order_preview_test already capture. The
/// chevron itself is asserted here instead of drawn.
void main() {
  setUpAll(() async {
    await loadBrandFonts();
    AppMotion.turnOffForTests();
  });
  tearDownAll(AppMotion.turnOnForTests);

  Future<void> openDetail(WidgetTester tester, Locale locale) async {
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
    // The chevron is direction-aware: the same icon mirrors in Arabic, so the
    // assertion holds in both languages without a frame per language.
    expect(find.byIcon(Icons.chevron_right_rounded), findsWidgets);
    await tester.tap(find.byType(RiderOrderCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(RiderOrderScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets(
    'the detail opens from the card in English',
    (t) => openDetail(t, const Locale('en')),
  );
  testWidgets(
    'the detail opens from the card in Arabic',
    (t) => openDetail(t, const Locale('ar')),
  );
}
