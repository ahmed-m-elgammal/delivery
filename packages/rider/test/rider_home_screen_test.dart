import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

void main() {
  Future<void> show(WidgetTester t, RiderOrdersRepository o, Locale l) async {
    await t.pumpWidget(
      MaterialApp(
        locale: l,
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderHomeScreen(orders: o, onSignOut: () {}),
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 2));
  }

  testWidgets('a card shows code, vendor, step, age and the cash to collect', (
    t,
  ) async {
    await show(
      t,
      FakeOrders([
        payload([card()], hasActivePart: true),
      ]),
      const Locale('en'),
    );
    expect(find.text('Order MK-4821'), findsOneWidget);
    expect(find.text('Nile Grill'), findsOneWidget);
    expect(find.text('Ready for pickup'), findsOneWidget);
    // one string: the pickup count and the age share a line
    expect(find.text('1 pickup · Ready 12 minutes ago'), findsOneWidget);
    // The number he asks for at the door, so the fee is in it while the fee
    // is still uncollected, and the line under it says where that fee goes:
    // 31.25 of the 216.25 is the company's, not his, and the card never
    // leaves him to work that out. This used to assert the fee amount was
    // absent, which was the card before the fee line stood on its own. On a
    // one-bag order the fee comes at that same door, so the line carries no
    // "first part delivered".
    expect(find.text('216.25 EGP'), findsOneWidget);
    expect(find.text('185 EGP'), findsNothing);
    expect(find.text('Delivery fee to the company 31.25 EGP'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Arabic shows the Arabic vendor name', (t) async {
    await show(
      t,
      FakeOrders([
        payload([card()], hasActivePart: true),
      ]),
      const Locale('ar'),
    );
    expect(find.text('مطعم النيل'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a non-rider sees no orders and a clear message', (t) async {
    await show(t, FakeOrders([const NotARiderException()]), const Locale('en'));
    expect(find.text('Your rider access is off'), findsOneWidget);
    expect(find.text('Ask the team to turn it back on'), findsOneWidget);
    expect(find.textContaining('Order '), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a failed first load offers retry', (t) async {
    final repo = FakeOrders([
      Exception('x'),
      payload([card()], hasActivePart: true),
    ]);
    await show(t, repo, const Locale('en'));
    await t.tap(find.text('Try again'));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Order MK-4821'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a failed refresh keeps the list and shows the stale banner', (
    t,
  ) async {
    final repo = FakeOrders([
      payload([card()], hasActivePart: true),
      Exception('offline'),
    ]);
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await show(t, repo, const Locale('en'));
    expect(find.byType(RiderJobCard), findsOneWidget);
    expect(find.byType(RiderStaleBanner), findsNothing);
    await t.pump(const Duration(seconds: 31));
    await t.pump();
    expect(repo.calls, 2);
    expect(find.byType(RiderJobCard), findsOneWidget);
    expect(find.byType(RiderStaleBanner), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('not a rider and no orders are different screens', (t) async {
    await show(
      t,
      FakeOrders([payload([], hasActivePart: false)]),
      const Locale('en'),
    );
    expect(find.byType(RiderNoOrdersState), findsOneWidget);
    expect(find.byType(RiderNotARiderState), findsNothing);
    await t.pumpWidget(const SizedBox());

    await show(t, FakeOrders([const NotARiderException()]), const Locale('en'));
    expect(find.byType(RiderNotARiderState), findsOneWidget);
    expect(find.byType(RiderNoOrdersState), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a poll and a pull landing together show each card once', (
    t,
  ) async {
    final repo = GatedOrders(payload([card()], hasActivePart: true));
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await show(t, repo, const Locale('en'));
    expect(find.byType(RiderJobCard), findsOneWidget);

    await t.pump(const Duration(seconds: 31)); // the poll starts a read
    await t.drag(find.byType(ListView), const Offset(0, 300));
    await t.pump(const Duration(milliseconds: 500)); // the pull asks for a read
    await t.pump(const Duration(milliseconds: 500));
    expect(repo.calls, 2, reason: 'the pull joined the read in flight');

    repo.pending.single.complete(
      RiderOrdersSnapshot.fromJson(
        payload(
          [card(), card(id: 'p2', number: 'MK-4822')],
          hasActivePart: true,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(RiderJobCard), findsNWidgets(2));
    expect(find.text('Order MK-4821'), findsOneWidget);
    expect(find.text('Order MK-4822'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the age comes from the server clock, not the phone', (t) async {
    await show(
      t,
      FakeOrders([
        payload(
          [card()],
          hasActivePart: true,
          serverTime: '2026-12-05T10:30:00+00:00',
        ),
      ]),
      const Locale('en'),
    );
    expect(find.text('1 pickup · Ready 42 minutes ago'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a read with no server time is a failed read, not a guess', (
    t,
  ) async {
    await show(
      t,
      FakeOrders([
        {
          'orders': [card()],
        },
      ]),
      const Locale('en'),
    );
    expect(find.byType(RiderJobCard), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a card with no ready time says so instead of staying silent', (
    t,
  ) async {
    await show(
      t,
      FakeOrders([
        payload([card(readyAt: null)], hasActivePart: true),
      ]),
      const Locale('en'),
    );
    expect(find.text('1 pickup · Ready time unknown'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a hung read reaches the stale banner and the next poll still '
      'runs', (t) async {
    final repo = HangingOrders(payload([card()], hasActivePart: true));
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await show(t, repo, const Locale('en'));
    await t.pump(const Duration(seconds: 31));
    expect(repo.calls, 2);
    expect(find.byType(RiderStaleBanner), findsNothing);
    await t.pump(const Duration(seconds: 11));
    await t.pump();
    expect(find.byType(RiderStaleBanner), findsOneWidget);
    expect(find.byType(RiderJobCard), findsOneWidget);
    await t.pump(const Duration(seconds: 30));
    expect(repo.calls, 3, reason: 'a hung read must not block later polls');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 15));
  });

  testWidgets('the stale banner stays put while the list is scrolled', (
    t,
  ) async {
    final many = [
      for (var i = 0; i < 12; i++) card(id: 'p$i', number: 'MK-${5000 + i}'),
    ];
    final repo = FakeOrders([
      payload(many, hasActivePart: true),
      Exception('offline'),
    ]);
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await show(t, repo, const Locale('en'));
    await t.pump(const Duration(seconds: 31));
    await t.pump();
    final before = t.getRect(find.byType(RiderStaleBanner));
    await t.drag(find.byType(ListView), const Offset(0, -900));
    await t.pump();
    expect(find.text('Order MK-5000'), findsNothing, reason: 'it did scroll');
    expect(t.getRect(find.byType(RiderStaleBanner)), before);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a signed-out rider gets a sign-in action, not a dead retry', (
    t,
  ) async {
    var signedOut = 0;
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderHomeScreen(
          orders: FakeOrders([const NotSignedInException()]),
          onSignOut: () => signedOut++,
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.byType(RiderSignedOutState), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    await t.tap(find.text('Sign in'));
    expect(signedOut, 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the not-a-rider state offers sign out', (t) async {
    var signedOut = 0;
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderHomeScreen(
          orders: FakeOrders([const NotARiderException()]),
          onSignOut: () => signedOut++,
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.tap(find.text('Sign out').last);
    expect(signedOut, 1);
    await t.pumpWidget(const SizedBox());
  });
  group('reload on return', () => _reloadOnReturn());
}

/// A change made in the detail reloads the list on the way back; a look with
/// no change does not.
void _reloadOnReturn() {
  Future<(FakeOrders, FakeActions)> open(WidgetTester t) async {
    final orders = FakeOrders([
      payload([card()], hasActivePart: true),
      payload([card(status: 'picked_up')], hasActivePart: true),
    ]);
    final actions = FakeActions([card(status: 'picked_up')]);
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderHomeScreen(
          orders: orders,
          actions: actions,
          onSignOut: () {},
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byType(RiderJobCard).first);
    await t.pumpAndSettle();
    return (orders, actions);
  }

  testWidgets('a detail that changed reloads the list on the way back', (
    t,
  ) async {
    final (orders, _) = await open(t);
    final before = orders.calls;
    t.state<NavigatorState>(find.byType(Navigator)).pop(true);
    await t.pumpAndSettle();
    expect(orders.calls, before + 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a detail opened and closed unchanged does not reload', (
    t,
  ) async {
    final (orders, _) = await open(t);
    final before = orders.calls;
    t.state<NavigatorState>(find.byType(Navigator)).pop(false);
    await t.pumpAndSettle();
    expect(orders.calls, before);
    await t.pumpWidget(const SizedBox());
  });
}
