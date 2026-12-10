import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// Two parts of one order are still in flight. The ledger gives the delivery
/// fee to whichever is delivered first (0028, 0060), so the server cannot send
/// a total, and the card must not make one up.
///
/// On the home this is now one job card for the whole order (0161): it prints
/// the order's cash figure when the server sends one, and nothing at all when
/// it does not. With one bag and no order figure it falls back to that bag's
/// own door figure, and to food alone when the server sent no door figure
/// either - labelled as food, with the fee note, never as a total.
void main() {
  Future<void> shell(WidgetTester t, Widget home, Locale l) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: l,
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: home,
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 2));
  }

  test('the total is the server\'s number and is never computed here', () {
    final given = RiderOrder.fromJson(card(cash: 18500, fee: 3125));
    expect(given.cashToCollectPiasters, 21625);
    final unknown = RiderOrder.fromJson(
      card(cash: 18500, fee: 3125, totalUnknown: true),
    );
    expect(unknown.cashToCollectPiasters, isNull);
    // an older server sends no field: not known, and never cash plus the fee
    final json = card(cash: 18500, fee: 3125)
      ..remove('cash_to_collect_piasters');
    expect(RiderOrder.fromJson(json).cashToCollectPiasters, isNull);
  });

  testWidgets(
    "two open parts: one job, the lead bag's food cash, and no sum",
    (t) async {
      await shell(
        t,
        RiderHomeScreen(
          orders: FakeOrders([
            payload([
              card(totalUnknown: true, orderId: 'o-1'),
              card(
                id: 'p2',
                number: 'MK-4821B',
                cash: 5000,
                totalUnknown: true,
                orderId: 'o-1',
              ),
            ], hasActivePart: true),
          ]),
          onSignOut: () {},
        ),
        const Locale('en'),
      );
      expect(find.byType(RiderJobCard), findsOneWidget);
      expect(find.text('2 pickups · Ready 12 minutes ago'), findsOneWidget);
      // what must not happen: the app naming food plus fee as a total, or the
      // order's aggregate, which no single door pays
      expect(find.text('216.25 EGP'), findsNothing);
      expect(find.text('81.25 EGP'), findsNothing);
      expect(find.text('91.25 EGP'), findsNothing);
      // each bag's own food cash, exactly as the server sent it, on its row
      expect(find.text('185 EGP'), findsOneWidget);
      expect(find.text('50 EGP'), findsOneWidget);
    },
  );

  testWidgets('Arabic names the same thing in spoken Egyptian', (t) async {
    await shell(
      t,
      RiderHomeScreen(
        orders: FakeOrders([
          payload([card(totalUnknown: true)], hasActivePart: true),
        ]),
        onSignOut: () {},
      ),
      const Locale('ar'),
    );
    expect(find.byType(RiderJobCard), findsOneWidget);
    // nothing is named as money the server did not send
    expect(find.textContaining('216.25'), findsNothing);
  });

  testWidgets('one bag left, no order figure: the bag door figure is exact', (
    t,
  ) async {
    await shell(
      t,
      RiderHomeScreen(
        orders: FakeOrders([
          payload([
            card(id: 'p2', cash: 5000, feeCollected: true),
          ], hasActivePart: true),
        ]),
        onSignOut: () {},
      ),
      const Locale('en'),
    );
    expect(find.text('You collect'), findsOneWidget);
    expect(find.text('50 EGP'), findsOneWidget);
    expect(find.text('Food cash'), findsNothing);
    expect(find.textContaining('first part delivered'), findsNothing);
  });

  testWidgets('the order screen: food headline, the fee line, no total', (
    t,
  ) async {
    await shell(
      t,
      RiderOrderScreen(
        order: RiderOrder.fromJson(card(totalUnknown: true)),
        actions: FakeActions([card()]),
        onCall: null,
      ),
      const Locale('en'),
    );
    expect(find.text('Food cash'), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('rider_cash_headline'))).data,
      '185 EGP',
    );
    expect(find.text('Food 185 EGP'), findsNothing);
    expect(find.byKey(const Key('rider_fee_note')), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('rider_fee_note'))).data,
      'Delivery fee to the company 31.25 EGP, collected with the first part delivered.',
    );
    expect(find.text('216.25 EGP'), findsNothing);
  });

  testWidgets('delivered with no total names food and fee, not a sum', (
    t,
  ) async {
    await shell(
      t,
      RiderOrderScreen(
        order: RiderOrder.fromJson(
          card(status: 'on_the_way', totalUnknown: true),
        ),
        actions: FakeActions([card(status: 'delivered')]),
        onCall: null,
      ),
      const Locale('en'),
    );
    await t.drag(find.byType(AppSwipeConfirm), const Offset(400, 0));
    await t.pumpAndSettle();
    expect(find.textContaining('185 EGP for the food'), findsOneWidget);
    expect(find.textContaining('delivery fee 31.25 EGP'), findsOneWidget);
    expect(
      find.textContaining('already collected on this order'),
      findsOneWidget,
    );
    expect(find.textContaining('216.25'), findsNothing);
  });
}
