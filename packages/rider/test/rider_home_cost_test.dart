import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';
import 'package:rider/src/presentation/rider_ledger_tile.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_orders.dart';
import 'support/fake_statement.dart';

/// What the two rider screens cost, stated as behaviour: a rebuild builds the
/// screenful rather than the history, entering the money tab is not a round
/// trip per tap, and the order poll does not run on a screen it cannot change
/// or while the app is in the background.
void main() {
  setUpAll(loadBrandFonts);

  FakeOrders orders() => FakeOrders([payload([], hasActivePart: false)]);

  RiderHomeScreen home(FakeOrders o, FakeStatement s) =>
      RiderHomeScreen(orders: o, onSignOut: () {}, statements: s);

  /// A tap and one frame: `pumpAndSettle` would run the home's poll timer and
  /// make the call counts below meaningless.
  Future<void> tap(WidgetTester t, String label) async {
    await t.tap(find.text(label));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
  }

  testWidgets('the ledger builds the screenful, not the history', (t) async {
    final repo = FakeStatement(
      first: statement(rows: ledgerRows(3000, topId: 3000)),
    );
    await pumpRider(t, Scaffold(body: RiderDoneView(statements: repo)));
    final built = t.widgetList(find.byType(RiderLedgerTile)).length;
    expect(
      built,
      lessThan(60),
      reason:
          '3,000 rows loaded; a rebuild must cost the viewport, not the list',
    );
  });

  testWidgets('a failed page keeps the rows and rebuilds only what is shown', (
    t,
  ) async {
    final repo = FakeStatement(
      first: statement(rows: ledgerRows(300, topId: 300)),
      // no second page: the tap fails, which is the state that used to rebuild
      // every loaded row from scratch
    );
    await pumpRider(t, Scaffold(body: RiderDoneView(statements: repo)));
    // the button sits at the end of the list: one drag to the end, clamped,
    // so the frame does not depend on how far a finger moved
    await t.drag(find.byType(CustomScrollView), const Offset(0, -40000));
    await t.pump();
    await t.tap(find.text('See older'));
    await t.pump();
    expect(find.textContaining("Couldn't load older"), findsOneWidget);
    expect(
      t.widgetList(find.byType(RiderLedgerTile)).length,
      lessThan(60),
      reason: '300 rows loaded and a page failed: the cost stays the viewport',
    );
  });

  testWidgets('flicking between the tabs reads the statement once', (t) async {
    final statements = FakeStatement(first: statement(rows: ledgerRows(5)));
    await pumpRider(t, home(orders(), statements));
    for (var i = 0; i < 4; i++) {
      await tap(t, 'Done');
      await tap(t, 'Now');
    }
    final opens = statements.calls.where((c) => c == null).length;
    expect(
      opens,
      1,
      reason: 'four visits inside the freshness window are one read',
    );
  });

  testWidgets('the order poll stops on the money tab and resumes on the list', (
    t,
  ) async {
    final o = orders();
    final statements = FakeStatement(first: statement(rows: ledgerRows(3)));
    await pumpRider(t, home(o, statements));
    expect(o.calls, greaterThanOrEqualTo(1));

    await tap(t, 'Done');
    final atDone = o.calls;
    await t.pump(const Duration(seconds: 95));
    expect(
      o.calls,
      atDone,
      reason: 'the money screen cannot be changed by a delivery poll',
    );

    await tap(t, 'Now');
    await t.pump(const Duration(seconds: 31));
    expect(
      o.calls,
      greaterThan(atDone),
      reason: 'back on the list the poll runs again',
    );
  });

  testWidgets('expired tab entry and app resume keep failed figures stale', (
    t,
  ) async {
    final repo = FakeStatement(first: statement(balance: 1000));
    await pumpRider(
      t,
      RiderHomeScreen(
        orders: orders(),
        onSignOut: () {},
        statements: repo,
        statementFreshFor: Duration.zero,
      ),
    );
    await tap(t, 'Done');
    final opens = repo.calls.length;
    final balance = t
        .widget<Text>(find.byKey(const Key('rider_done_balance')))
        .data;
    repo.failRefresh = true;
    await tap(t, 'Now');
    await tap(t, 'Done');
    expect(repo.calls.length, opens + 1);
    expect(
      t.widget<Text>(find.byKey(const Key('rider_done_balance'))).data,
      balance,
    );
    expect(find.textContaining('out of date'), findsOneWidget);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await t.pump();
    expect(repo.calls.length, opens + 2);
    expect(find.textContaining('out of date'), findsOneWidget);
    repo.failRefresh = false;
    await t.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(repo.calls.length, opens + 3);
    expect(find.textContaining('out of date'), findsNothing);
  });

  testWidgets('background pauses orders; resuming Now reads immediately', (
    t,
  ) async {
    final o = orders();
    await pumpRider(t, home(o, FakeStatement(first: statement())));
    final before = o.calls;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(seconds: 95));
    expect(o.calls, before);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(o.calls, before + 1);
  });
}
