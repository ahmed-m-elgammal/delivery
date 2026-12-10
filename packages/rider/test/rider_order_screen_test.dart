import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';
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

  /// The step under the screen, dragged the whole way: the one gesture that
  /// takes it. A drag from the middle of the bar covers more than the pass
  /// distance, so the step lands.
  Future<void> swipe(WidgetTester t) async {
    await t.drag(find.byType(AppSwipeConfirm), const Offset(400, 0));
    await t.pumpAndSettle();
  }

  /// The report sheet behind the flag in the app bar.
  Future<void> openReport(WidgetTester t) async {
    await t.tap(find.byTooltip('Report a problem'));
    await t.pumpAndSettle();
  }

  testWidgets('shows vendor, customer, items, cash and the fee line', (
    t,
  ) async {
    await show(t, FakeActions([card()]));
    expect(find.text('Nile Grill'), findsOneWidget);
    expect(find.text('Mona'), findsOneWidget);
    expect(find.text('2 × Kofta'), findsOneWidget);
    // What he asks for at the door: the food plus the fee while the fee is
    // still uncollected on this order (0084, 0028: the rider's cash entry
    // carries the fee on the first delivered part).
    expect(find.text('216.25 EGP'), findsOneWidget);
    expect(find.text('Food 185 EGP'), findsOneWidget);
    expect(find.text('Delivery fee 31.25 EGP'), findsOneWidget);
    expect(find.text('Charged once for the order.'), findsOneWidget);
    expect(find.text('Already collected on this order.'), findsNothing);
    expect(find.text('Swipe to confirm pickup'), findsOneWidget);
  });

  testWidgets('the last cash line scrolls clear of the pinned button', (
    t,
  ) async {
    await show(t, FakeActions([card()]));
    final line = find.text('Not your money. You collect it once per order.');
    await t.scrollUntilVisible(line, 120);
    await t.pumpAndSettle();
    // The button is pinned, so the line has to end above it rather than under
    // it: a line he can only read behind a button is a line he will not read.
    final lineBottom = t.getRect(line).bottom;
    final buttonTop = t.getRect(find.byType(AppSwipeConfirm)).top;
    expect(lineBottom, lessThanOrEqualTo(buttonTop));
  });

  testWidgets('a fee already collected leaves the food as the number', (
    t,
  ) async {
    await show(t, FakeActions([card()]), feeCollected: true);
    // The fee rides with the first delivered part of the order; on a later
    // part he asks for the food only.
    expect(find.text('185 EGP'), findsOneWidget);
    expect(find.text('216.25 EGP'), findsNothing);
    expect(
      find.text('The delivery fee was already collected on this order.'),
      findsOneWidget,
    );
    expect(
      find.text('Not your money. You collect it once per order.'),
      findsNothing,
    );
  });

  testWidgets('in Arabic a Latin address keeps its own order', (t) async {
    // past pickup, where the drop-off is open: the branch address and the
    // customer's are both on the screen and both are free text
    await show(t, FakeActions([card()]), status: 'picked_up', locale: const Locale('ar'));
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
    expect(
      find.text('The delivery fee was already collected on this order.'),
      findsOneWidget,
    );
  });

  testWidgets('the two call buttons dial the branch and the customer', (
    t,
  ) async {
    final dialed = <String>[];
    await show(t, FakeActions([card()]), onCall: dialed.add);
    // The customer's number sits behind an icon button, never in text: the
    // branch's is a labelled link under its address.
    await t.tap(find.text('Call branch'));
    final call = find.widgetWithIcon(AppIconButton, Icons.call_rounded);
    await t.scrollUntilVisible(call, 120);
    await t.pumpAndSettle();
    await t.tap(call);
    expect(dialed, ['+201000000001', '+201000000002']);
  });

  testWidgets('without a way to dial the call buttons are not shown', (
    t,
  ) async {
    await show(t, FakeActions([card()]));
    expect(find.text('Call customer'), findsNothing);
    expect(find.text('Call branch'), findsNothing);
    expect(find.widgetWithIcon(AppIconButton, Icons.call_rounded), findsNothing);
    expect(find.text('Mona'), findsOneWidget);
  });

  testWidgets('the button takes the next step and the label moves on', (
    t,
  ) async {
    final actions = FakeActions([card(status: 'picked_up')]);
    await show(t, actions);
    await swipe(t);
    expect(actions.taken, ['p1:picked_up']);
    expect(find.text("Swipe: I'm on the way"), findsOneWidget);
  });

  // One order, one figure, three screens: the list he taps, the screen he
  // reads, and the step he cannot undo. A shared expression is easy to write
  // and easy to unpick later, so this reads the rendered text of all three
  // and says which two disagree.
  testWidgets('the card, the headline and the dialog print one figure', (
    t,
  ) async {
    final order = RiderOrder.fromJson(card(status: 'on_the_way'));
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: Scaffold(
          body: RiderJobCard(
            job: groupIntoJobs([order]).single,
            now: DateTime.now(),
          ),
        ),
      ),
    );
    await t.pump();
    final onCard = t
        .widget<Text>(find.byKey(const Key('rider_part_cash_p1')))
        .data!;

    await show(
      t,
      FakeActions([card(status: 'delivered')]),
      status: 'on_the_way',
    );
    final onScreen = t
        .widget<Text>(find.byKey(const Key('rider_cash_headline')))
        .data!;
    await swipe(t);
    final inDialog =
        (t.widget<AlertDialog>(find.byType(AlertDialog)).content! as Text)
            .data!;

    expect(
      onScreen,
      onCard,
      reason: 'the list card and the screen headline disagree',
    );
    expect(
      inDialog,
      contains(onCard),
      reason: 'the dialog and the screen headline disagree',
    );
    // And the figure itself, so three screens agreeing on a wrong number
    // cannot pass: the food plus the fee while the fee is still uncollected,
    // because the first delivered part carries it (rules-v1 Q5, Q11).
    expect(onCard, '216.25 EGP');
  });

  testWidgets('delivered asks first and a cancel takes no step', (t) async {
    final actions = FakeActions([card(status: 'delivered')]);
    await show(t, actions, status: 'on_the_way');
    await swipe(t);
    expect(find.text('Delivered?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(actions.taken, isEmpty);
    await swipe(t);
    await t.tap(find.text('Confirm'));
    await t.pumpAndSettle();
    expect(actions.taken, ['p1:delivered']);
  });

  testWidgets('a wrong step shows the message and keeps the button', (t) async {
    await show(t, FakeActions([const WrongStepException()]));
    await swipe(t);
    expect(
      find.text('This order moved on already. Go back and refresh your list.'),
      findsOneWidget,
    );
    expect(find.text('Swipe to confirm pickup'), findsOneWidget);
  });

  testWidgets('the way out is offered before pickup and gone after it', (
    t,
  ) async {
    await show(t, FakeActions([card()]));
    await openReport(t);
    expect(find.text("Can't take it"), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await show(t, FakeActions([card()]), status: 'picked_up');
    await openReport(t);
    expect(find.text("Can't take it"), findsNothing);
  });

  testWidgets('an order he carries but cannot move yet still offers it', (
    t,
  ) async {
    // an admin can put a rider on an order the kitchen has not finished (0053),
    // and then there is no step button at all
    await show(t, FakeActions([card()]), status: 'placed');
    // no step to take, so no swipe: the way out is the only move on the screen
    expect(find.byType(AppSwipeConfirm), findsNothing);
    await openReport(t);
    expect(find.text("Can't take it"), findsOneWidget);
  });

  testWidgets('handing it back asks first, and keeping it changes nothing', (
    t,
  ) async {
    final actions = FakeActions([card()]);
    await show(t, actions);
    await openReport(t);
    await t.tap(find.text("Can't take it"));
    await t.pumpAndSettle();
    expect(find.text('Hand this order back?'), findsOneWidget);
    await t.tap(find.text('Keep it'));
    await t.pumpAndSettle();
    expect(find.text('Hand this order back?'), findsNothing);
    expect(actions.dropped, isEmpty);
    expect(find.byType(RiderOrderScreen), findsOneWidget);
  });

  testWidgets('a refusal past pickup says where to go, and the action goes', (
    t,
  ) async {
    final actions = FakeActions([
      card(),
    ], dropStep: const AfterPickupException());
    await show(t, actions);
    await openReport(t);
    await t.tap(find.text("Can't take it"));
    await t.pumpAndSettle();
    await t.tap(find.text('Hand it back'));
    await t.pumpAndSettle();
    expect(find.text('Call support to hand this order back.'), findsOneWidget);
    // the order moved on under him, so nothing is left that can only fail
    await openReport(t);
    expect(find.text("Can't take it"), findsNothing);
    expect(find.byType(RiderOrderScreen), findsOneWidget);
    expect(actions.dropped, ['p1']);
  });

  testWidgets('a ready bag on a ledgered order offers support, not an action', (
    t,
  ) async {
    // the honest state for it: the order's fee is already written because a bag
    // of that order was delivered, so the server refuses a drop on this bag too
    await show(t, FakeActions([card()]), feeCollected: true);
    expect(find.text('Call support to hand this order back.'), findsOneWidget);
    await openReport(t);
    expect(find.text("Can't take it"), findsNothing);
  });

  testWidgets('confirming hands it back and closes the screen with true', (
    t,
  ) async {
    final actions = FakeActions([card()]);
    bool? popped;
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              popped = await Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (_) => RiderOrderScreen(
                    order: RiderOrder.fromJson(card()),
                    actions: actions,
                    onCall: null,
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await openReport(t);
    await t.tap(find.text("Can't take it"));
    await t.pumpAndSettle();
    await t.tap(find.text('Hand it back'));
    await t.pumpAndSettle();
    expect(actions.dropped, ['p1']);
    expect(popped, isTrue);
    expect(find.byType(RiderOrderScreen), findsNothing);
  });
}
