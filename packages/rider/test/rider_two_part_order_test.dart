import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';
import 'support/rider_wire_payloads.dart';

/// The rider's own screen on an order with two vendor bags.
///
/// The payload is `rider_orders()` from a real database after the rider took a
/// two-vendor order: one order, two bags, each with its own vendor, branch and
/// food. One order is one job (Ali's rule: one order, one rider, the second bag
/// joins the rider already carrying the first), so this is the file that fails
/// if the home goes back to one card per bag, drops a bag from the job, prints
/// one bag's cash for the whole order, or leads with the wrong step.
class _FromPayload implements RiderOrdersRepository {
  _FromPayload(this.payload);

  final String payload;

  @override
  Future<RiderOrdersSnapshot> load() async =>
      RiderOrdersSnapshot.fromJson(jsonDecode(payload) as Map<String, dynamic>);
}

Future<void> _pump(WidgetTester t, String payload, {bool withActions = false}) async {
  await t.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      theme: brandTestTheme(),
      localizationsDelegates: RiderLocalizations.localizationsDelegates,
      supportedLocales: RiderLocalizations.supportedLocales,
      home: RiderHomeScreen(
        orders: _FromPayload(payload),
        // the list only opens a bag when the screen has actions to run on it
        actions: withActions
            ? FakeActions([
                RiderOrder.fromJson(
                  jsonDecode(riderActionPayload) as Map<String, dynamic>,
                ),
              ])
            : null,
        links: RiderOrderLinks(call: (_) {}),
        onSignOut: () {},
      ),
    ),
  );
  await t.pump();
  await t.pump(const Duration(seconds: 2));
}

void main() {
  testWidgets('one order with two bags is one job with two pickups', (t) async {
    await _pump(t, riderOrdersTwoStepsPayload);

    final cards = t.widgetList<RiderJobCard>(find.byType(RiderJobCard)).toList();
    expect(
      cards,
      hasLength(1),
      reason: 'one order is one job, not one card per bag',
    );
    final job = cards.single.job;
    expect(job.pickupCount, 2, reason: 'both bags are pickups on the job');
    expect(
      job.parts.map((p) => p.partId),
      ['c0a14000-0000-4000-8000-000000000001', 'c0a14000-0000-4000-8000-000000000002'],
    );
    // The headline step is the least advanced open bag, worked out by the
    // server from status_steps.position: one bag picked up, one still ready.
    expect(job.statusCode, 'ready');
    // The money is each bag's own, on its own row: 0157 sends no per-bag door
    // figure here, so each row is that bag's food cash. The order's 9125 covers
    // the bag still with the other shop, so no single door pays it and the card
    // does not print it.
    expect(RiderPartCash.of(job.parts[0]).piasters, 1000);
    expect(RiderPartCash.of(job.parts[1]).piasters, 5000);
    expect(RiderPartCash.of(job.parts[1]).source, RiderJobCash.food);

    expect(find.text('Order MK-000008'), findsOneWidget);
    expect(find.text('Nile Grill'), findsOneWidget);
    expect(find.text('Noor Market'), findsOneWidget);
    // one string now: the separator lives in the ARB, not beside it
    expect(find.text('2 pickups · Ready just now'), findsOneWidget);
    expect(find.text('10 EGP'), findsOneWidget);
    expect(find.text('50 EGP'), findsOneWidget);
    expect(find.text('91.25 EGP'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('each pickup keeps its own step on the one job', (t) async {
    await _pump(t, riderOrdersTwoStepsPayload);

    final job = t.widgetList<RiderJobCard>(find.byType(RiderJobCard)).single.job;
    expect(
      job.parts.map((p) => p.status),
      ['picked_up', 'ready'],
      reason: 'the bags move independently; the headline is only the slowest',
    );
    // one pill for the job, one per pickup
    expect(find.byType(AppStatusPill), findsNWidgets(3));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('tapping a pickup opens that bag, not the other', (t) async {
    await _pump(t, riderOrdersTwoStepsPayload, withActions: true);

    await t.tap(find.text('Noor Market'));
    await t.pumpAndSettle();

    final screen = t.widgetList<RiderOrderScreen>(find.byType(RiderOrderScreen));
    expect(screen, hasLength(1));
    // The bag that opened, by id: a screen exists for either row, so "a screen
    // exists" passes even if both rows open bag one.
    expect(
      screen.single.order.partId,
      'c0a14000-0000-4000-8000-000000000002',
      reason: 'the row he tapped is the bag that opens',
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the card itself opens the first bag', (t) async {
    await _pump(t, riderOrdersTwoStepsPayload, withActions: true);

    // The header, not a row: the card this replaced was tappable whole, and a
    // single-bag order must not make the rider hit one row to open his only
    // bag.
    await t.tap(find.text('Order MK-000008'));
    await t.pumpAndSettle();

    final screen = t.widgetList<RiderOrderScreen>(find.byType(RiderOrderScreen));
    expect(screen, hasLength(1));
    expect(screen.single.order.partId, 'c0a14000-0000-4000-8000-000000000001');
    await t.pumpWidget(const SizedBox());
  });
}
