import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/fake_orders.dart';

/// The rider home's way back into the customer app. A rider with no deliveries
/// at all is the case that must never be trapped, so the row sits outside the
/// list.
///
/// Every payload here carries has_active_part. Without it
/// RiderOrdersSnapshot.fromJson reads the answer as a failed read, the screen
/// lands in the error state, and the row still shows: the cases would then be
/// asserting about a screen that never loaded. Each case therefore also checks
/// the state it means to be in, so a broken fixture cannot pass.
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
    expect(find.text("We couldn't load your orders."), findsNothing);
  }

  testWidgets('the rider home offers the way back to shopping', (tester) async {
    var tapped = 0;
    await pump(
      tester,
      FakeOrders([
        payload([card()], hasActivePart: true),
      ]),
      shop: () => tapped++,
    );
    expect(find.byType(RiderOrderCard), findsOneWidget);
    expect(find.text('Shop as a customer'), findsOneWidget);
    await tester.tap(find.text('Shop as a customer'));
    expect(tapped, 1);
  });

  testWidgets('a rider with no deliveries at all still has a way out', (
    tester,
  ) async {
    await pump(
      tester,
      FakeOrders([payload([], hasActivePart: false)]),
      shop: () {},
    );
    expect(find.text('No orders assigned'), findsOneWidget);
    expect(find.text('Shop as a customer'), findsOneWidget);
  });

  testWidgets('with no deliveries the way out is the primary action', (
    tester,
  ) async {
    await pump(
      tester,
      FakeOrders([payload([], hasActivePart: false)]),
      shop: () {},
    );
    expect(find.text('No orders assigned'), findsOneWidget);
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
    await pump(
      tester,
      FakeOrders([
        payload([card()], hasActivePart: true),
      ]),
      shop: () {},
    );
    expect(find.byType(RiderOrderCard), findsOneWidget);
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
    await pump(
      tester,
      FakeOrders([
        payload([card()], hasActivePart: true),
      ]),
    );
    expect(find.byType(RiderOrderCard), findsOneWidget);
    expect(find.text('Shop as a customer'), findsNothing);
  });
}
