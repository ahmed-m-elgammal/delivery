import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The server's total and the sum of the client's own parts are two different
/// numbers here on purpose: 200 EGP for an order whose food is 185 and whose
/// fee is 31.25, which add to 216.25.
///
/// Every other present-total assertion in this package is satisfied by the
/// client's arithmetic as well as by the server's answer, because the fixture
/// derives the field as cash plus fee. A client that stopped reading
/// `cash_to_collect_piasters` and summed the two itself would print 216.25 EGP
/// and pass all of them. These cases fail unless the screens print 200 EGP, so
/// the number on screen is the server's and not one this app can compute.
void main() {
  const serverTotal = 20000;
  const derived = 21625;

  test('the parsed total is the server\'s number, not cash plus fee', () {
    final order = RiderOrder.fromJson(card(totalPiasters: serverTotal));
    expect(order.cashToCollectPiasters, serverTotal);
    expect(order.cashToCollectPiasters, isNot(derived));
    // the parts still say what they always said, so the disagreement is real
    expect(order.cashPiasters, 18500);
    expect(order.deliveryFeePiasters, 3125);
  });

  Future<void> shell(WidgetTester t, Widget home) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: home,
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 2));
  }

  testWidgets('the home card prints the server\'s total, not the sum', (
    t,
  ) async {
    await shell(
      t,
      RiderHomeScreen(
        orders: FakeOrders([
          payload([card(totalPiasters: serverTotal)], hasActivePart: true),
        ]),
        onSignOut: () {},
      ),
    );
    // the home draws one job card per order now, so the figure is found by
    // what it prints rather than by the bag card's key
    expect(find.text('200 EGP'), findsOneWidget);
    // what must not happen: the number this app could have computed itself
    expect(find.text('216.25 EGP'), findsNothing);
    expect(find.textContaining('216'), findsNothing);
  });

  testWidgets('the order screen prints the server\'s total, not the sum', (
    t,
  ) async {
    await shell(
      t,
      RiderOrderScreen(
        order: RiderOrder.fromJson(card(totalPiasters: serverTotal)),
        actions: FakeActions([card()]),
        onCall: (_) {},
      ),
    );
    expect(
      t.widget<Text>(find.byKey(const Key('rider_cash_headline'))).data,
      '200 EGP',
    );
    expect(find.text('216.25 EGP'), findsNothing);
    expect(find.textContaining('216'), findsNothing);
    // the split lines are still there, so this is the with-total layout and
    // not the fee-open one, which would show the food as the headline
    expect(find.text('Food 185 EGP'), findsOneWidget);
    expect(find.text('Delivery fee to the company 31.25 EGP'), findsOneWidget);
  });
}
