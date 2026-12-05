import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

void main() {
  Future<void> show(
    WidgetTester t,
    FakeActions actions, {
    String status = 'ready',
    Locale locale = const Locale('en'),
    void Function(String)? onCall,
    bool feeCollected = false,
  }) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: locale,
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderOrderScreen(
          order: RiderOrder.fromJson(
            card(status: status, feeCollected: feeCollected),
          ),
          actions: actions,
          onCall: onCall,
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('shows vendor, customer, items, cash and the fee line', (
    t,
  ) async {
    await show(t, FakeActions([card()]));
    expect(find.text('Nile Grill'), findsOneWidget);
    expect(find.text('Mona'), findsOneWidget);
    expect(find.text('2 x Kofta'), findsOneWidget);
    expect(find.text('185 EGP'), findsOneWidget);
    expect(find.text('Delivery fee 31.25 EGP'), findsOneWidget);
    expect(
      find.text('Collected once for the order, not per bag.'),
      findsOneWidget,
    );
    expect(find.text('Already collected on this order.'), findsNothing);
    expect(find.text('Mark as picked up'), findsOneWidget);
  });

  testWidgets('in Arabic a Latin address keeps its own order', (t) async {
    await show(t, FakeActions([card()]), locale: const Locale('ar'));
    for (final address in ['9 Road 233', '12 Street 9']) {
      expect(find.text(address), findsOneWidget);
      expect(
        t.widget<Text>(find.text(address)).textDirection,
        TextDirection.ltr,
        reason: address,
      );
    }
  });

  testWidgets('a collected fee says so', (t) async {
    await show(t, FakeActions([card()]), feeCollected: true);
    expect(find.text('Already collected on this order.'), findsOneWidget);
  });

  testWidgets('the two call buttons dial the branch and the customer', (
    t,
  ) async {
    final dialed = <String>[];
    await show(t, FakeActions([card()]), onCall: dialed.add);
    await t.tap(find.text('Call customer'));
    await t.tap(find.text('Call branch'));
    expect(dialed, ['+201000000002', '+201000000001']);
  });

  testWidgets('without a way to dial the call buttons are not shown', (
    t,
  ) async {
    await show(t, FakeActions([card()]));
    expect(find.text('Call customer'), findsNothing);
    expect(find.text('Call branch'), findsNothing);
    expect(find.text('Mona'), findsOneWidget);
  });

  testWidgets('the button takes the next step and the label moves on', (
    t,
  ) async {
    final actions = FakeActions([card(status: 'picked_up')]);
    await show(t, actions);
    await t.tap(find.text('Mark as picked up'));
    await t.pump();
    await t.pump();
    expect(actions.taken, ['p1:picked_up']);
    expect(find.text('Mark as on the way'), findsOneWidget);
  });

  testWidgets('delivered asks first and a cancel takes no step', (t) async {
    final actions = FakeActions([card(status: 'delivered')]);
    await show(t, actions, status: 'on_the_way');
    await t.tap(find.text('Mark as delivered'));
    await t.pumpAndSettle();
    expect(find.text('Delivered?'), findsOneWidget);
    expect(
      find.textContaining('collected 185 EGP for this bag'),
      findsOneWidget,
    );
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(actions.taken, isEmpty);
    await t.tap(find.text('Mark as delivered'));
    await t.pumpAndSettle();
    await t.tap(find.text('Confirm'));
    await t.pumpAndSettle();
    expect(actions.taken, ['p1:delivered']);
  });

  testWidgets('a wrong step shows the message and keeps the button', (t) async {
    await show(t, FakeActions([const WrongStepException()]));
    await t.tap(find.text('Mark as picked up'));
    await t.pump();
    await t.pump();
    expect(
      find.text(
        'This order was already moved on. Go back to refresh your list.',
      ),
      findsOneWidget,
    );
    expect(find.text('Mark as picked up'), findsOneWidget);
  });
}
