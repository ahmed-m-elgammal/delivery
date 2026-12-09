
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/rider_wire_payloads.dart';

/// The rider's own screen on an order with two vendor bags.
///
/// The payload is `rider_orders()` from a real database after the rider took a
/// two-vendor order: one order, two bags, each with its own vendor, branch and
/// food. Nothing else in the rider suite has two parts on one order, so this is
/// the file that fails if the list starts showing one bag, merges them, or
/// prints one bag's cash for both.
class _FromPayload implements RiderOrdersRepository {
  _FromPayload(this.payload);

  final String payload;

  @override
  Future<RiderOrdersSnapshot> load() async =>
      RiderOrdersSnapshot.fromJson(jsonDecode(payload) as Map<String, dynamic>);
}

void main() {
  testWidgets('both bags of one order are on the list, each with its own '
      'pickup', (t) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: RiderHomeScreen(
          orders: _FromPayload(riderOrdersTwoStepsPayload),
          onSignOut: () {},
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 2));

    final cards = t
        .widgetList<RiderOrderCard>(find.byType(RiderOrderCard))
        .toList();
    expect(cards, hasLength(2), reason: 'one card per bag, not one per order');
    expect(
      cards.map((c) => c.order.partId),
      ['c0a14000-0000-4000-8000-000000000001', 'c0a14000-0000-4000-8000-000000000002'],
    );
    // the same order, twice: two pickups to run, not two orders
    expect(find.text('Order MK-000008'), findsNWidgets(2));
    // each card names the shop he collects from and its own food
    expect(find.text('Nile Grill'), findsOneWidget);
    expect(find.text('Noor Market'), findsOneWidget);
    expect(cards.first.order.cashPiasters, 1000);
    expect(cards.last.order.cashPiasters, 5000);
    expect(cards.first.order.status, 'picked_up');
    expect(cards.last.order.status, 'ready');
    expect(cards.first.order.branchName, 'Downtown');
    expect(cards.last.order.branchName, 'Zamalek');
    await t.pumpWidget(const SizedBox());
  });
}
