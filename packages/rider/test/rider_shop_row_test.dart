import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/fake_orders.dart';

/// The rider home's way back into the customer app. A rider with no deliveries
/// at all is the case that must never be trapped, so the row sits outside the
/// list.
void main() {
  Future<void> pump(
    WidgetTester tester,
    RiderOrdersRepository orders, {
    VoidCallback? shop,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: AppTheme.light(),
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
  }

  testWidgets('the rider home offers the way back to shopping', (tester) async {
    var tapped = 0;
    await pump(tester, FakeOrders([payload([card()])]), shop: () => tapped++);
    expect(find.text('Shop as a customer'), findsOneWidget);
    await tester.tap(find.text('Shop as a customer'));
    expect(tapped, 1);
  });

  testWidgets('a rider with no deliveries at all still has a way out', (
    tester,
  ) async {
    await pump(tester, FakeOrders([payload(const [])]), shop: () {});
    expect(find.text('Shop as a customer'), findsOneWidget);
  });

  testWidgets('with no deliveries the way out is the primary action', (
    tester,
  ) async {
    await pump(tester, FakeOrders([payload(const [])]), shop: () {});
    expect(
      tester
          .widget<AppButton>(
            find.widgetWithText(AppButton, 'Shop as a customer'),
          )
          .kind,
      AppButtonKind.primary,
    );
  });

  testWidgets('with deliveries above it, it stays quiet', (tester) async {
    await pump(tester, FakeOrders([payload([card()])]), shop: () {});
    expect(
      tester
          .widget<AppButton>(
            find.widgetWithText(AppButton, 'Shop as a customer'),
          )
          .kind,
      AppButtonKind.secondary,
    );
  });

  testWidgets('and a build with no side choice does not show it', (
    tester,
  ) async {
    await pump(tester, FakeOrders([payload([card()])]));
    expect(find.text('Shop as a customer'), findsNothing);
  });
}
