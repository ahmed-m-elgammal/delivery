import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The three money states 0101's rider_card_json sends, rendered by the screens
/// a rider reads: the order screen at the door and the card on his list.
///
/// The server picks the state and the client prints it. NULL is not zero: null
/// means the server cannot name the fee's carrier yet and the screen says so,
/// while zero is a real zero and must read as a figure. The fee already
/// ledgered case is the part's cash.
///
/// There is no discounted case, because 0101 cannot send one: the headline is
/// items minus vendor and promo discount, plus fee minus delivery discount, and
/// the two lines printed under it are exactly those two figures, so a headline
/// the lines do not add up to has no server path.
void main() {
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

  Widget orderScreen(Map<String, dynamic> c) => RiderOrderScreen(
    order: RiderOrder.fromJson(c),
    actions: FakeActions([c]),
    onCall: (_) {},
  );

  Widget homeCard(Map<String, dynamic> c) => RiderHomeScreen(
    orders: FakeOrders([
      payload([c], hasActivePart: true),
    ]),
    onSignOut: () {},
  );

  String headline(WidgetTester t) =>
      t.widget<Text>(find.byKey(const Key('rider_cash_headline'))).data!;

  testWidgets('a real zero is a figure, never the fee-open copy', (t) async {
    final zero = cardZero();
    await shell(t, orderScreen(zero));
    expect(headline(t), '0 EGP');
    expect(find.text('You collect from the customer'), findsOneWidget);
    expect(find.text('Food 0 EGP'), findsOneWidget);
    expect(
      find.text('The delivery fee was already collected on this order.'),
      findsOneWidget,
    );
    // what must not happen: a zero read as "the server does not know yet"
    expect(find.text('Food cash'), findsNothing);
    expect(find.textContaining('first part delivered'), findsNothing);
  });

  testWidgets('a zero on the card is a figure too', (t) async {
    await shell(t, homeCard(cardZero()));
    // the home draws one job card per order now, so the figure is found by
    // what it prints rather than by the bag card's key
    expect(find.text('0 EGP'), findsOneWidget);
    expect(find.text('Food cash'), findsNothing);
    expect(find.textContaining('first part delivered'), findsNothing);
  });

  testWidgets('fee already ledgered: the part\'s cash and the note saying so', (
    t,
  ) async {
    await shell(t, orderScreen(cardFeeLedgered()));
    expect(headline(t), '185 EGP');
    expect(find.text('You collect from the customer'), findsOneWidget);
    expect(
      find.text('The delivery fee was already collected on this order.'),
      findsOneWidget,
    );
    // the fee is not added on top of a fee that is already written
    expect(find.text('216.25 EGP'), findsNothing);
  });

  testWidgets('another part in flight: no figure, and the fee named', (
    t,
  ) async {
    await shell(t, orderScreen(cardOtherPartInFlight()));
    expect(headline(t), '185 EGP');
    expect(find.text('Food cash'), findsOneWidget);
    expect(
      find.text(
        'Delivery fee to the company 31.25 EGP, collected with the first part delivered.',
      ),
      findsOneWidget,
    );
    expect(find.text('216.25 EGP'), findsNothing);
  });
}
