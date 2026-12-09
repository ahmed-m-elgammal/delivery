import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The money on the job card is always a figure the rider can act on at the
/// next door.
///
/// The ledger pays a bag's items minus discounts at that door and puts the
/// order's one fee on the first bag delivered (0028:213-224). So a bag's own
/// `cash_to_collect_piasters` is what the next door pays and may be called
/// "You collect"; where the server sends none (0157 nulls it while another bag
/// of the order is open) the card prints the lead bag's food cash as "Food
/// cash" and keeps the fee line. The order's `order_cash_piasters` covers bags
/// still with another shop, so it is never printed here: a rider reading it
/// beside one pickup would collect 41.25 at a door that pays 50.
void main() {
  Future<void> pump(WidgetTester t, List<Map<String, dynamic>> bags) async {
    final job = groupIntoJobs([
      for (final json in bags) RiderOrder.fromJson(json),
    ]).single;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: Scaffold(
          body: RiderJobCard(job: job, now: DateTime(2026, 12, 5, 10)),
        ),
      ),
    );
    await t.pump();
  }

  String figure(WidgetTester t, String partId) => t
      .widget<Text>(find.byKey(Key('rider_job_cash_$partId')))
      .data!;

  testWidgets('both bags open: the lead bag\'s food, never the order cash', (
    t,
  ) async {
    // 0157 sends null cash_to_collect_piasters while another bag is open, and
    // 0161 sends the order figure: 1000 + 5000 + the 3125 fee
    await pump(t, [
      card(
        status: 'picked_up',
        orderId: 'o-1',
        orderStatus: 'ready',
        cash: 18500,
        totalUnknown: true,
        orderCash: 9125,
      ),
      card(
        id: 'p2',
        status: 'ready',
        orderId: 'o-1',
        orderStatus: 'ready',
        cash: 5000,
        totalUnknown: true,
        orderCash: 9125,
        vendorEn: 'Noor Market',
      ),
    ]);

    // the next door is the ready bag, so its food cash is the figure
    expect(find.text('Food cash'), findsOneWidget);
    expect(figure(t, 'o-1'), '50 EGP');
    expect(find.text('You collect'), findsNothing);
    // the order's aggregate is nowhere on the card
    expect(find.text('91.25 EGP'), findsNothing);
    // the fee is still to come, so the card says where it goes
    expect(
      find.text(
        'Delivery fee to the company 31.25 EGP, collected with the first part delivered.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('one bag open, another part in flight: food, and the fee line', (
    t,
  ) async {
    await pump(t, [
      card(
        status: 'ready',
        orderId: 'o-1',
        orderStatus: 'ready',
        cash: 5000,
        totalUnknown: true,
        orderCash: 9125,
        vendorEn: 'Noor Market',
      ),
    ]);

    expect(find.text('Food cash'), findsOneWidget);
    expect(figure(t, 'o-1'), '50 EGP');
    expect(find.text('You collect'), findsNothing);
    expect(find.text('91.25 EGP'), findsNothing);
    expect(
      find.text(
        'Delivery fee to the company 31.25 EGP, collected with the first part delivered.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('first bag delivered, second still out: the next door figure', (
    t,
  ) async {
    // the server sends only the open bag now, and the fee went with the first
    // delivery, so this bag's own figure is what the next door pays
    await pump(t, [
      card(
        status: 'ready',
        orderId: 'o-1',
        orderStatus: 'ready',
        cash: 5000,
        feeCollected: true,
        orderCash: 5000,
        vendorEn: 'Noor Market',
      ),
    ]);

    expect(find.text('You collect'), findsOneWidget);
    expect(figure(t, 'o-1'), '50 EGP');
    expect(find.text('Food cash'), findsNothing);
    // the fee is already collected, so the line would be a lie
    expect(find.byKey(const Key('rider_job_fee_with_first')), findsNothing);
  });

  testWidgets('a single-bag order: the door figure, fee inside it', (
    t,
  ) async {
    await pump(t, [
      card(id: 'p1', status: 'ready', cash: 18500, fee: 3125),
    ]);

    expect(find.text('You collect'), findsOneWidget);
    expect(figure(t, 'p1'), '216.25 EGP');
    expect(find.text('Food cash'), findsNothing);
    // this door's figure carries the fee, so the line names the fee and does
    // not promise it "with the first part delivered", which would read later
    expect(find.text('Delivery fee to the company 31.25 EGP'), findsOneWidget);
  });

  testWidgets('an older server, one bag, no door figure: food, and it says so', (
    t,
  ) async {
    await pump(t, [
      card(id: 'p1', status: 'ready', cash: 18500, fee: 3125, totalUnknown: true),
    ]);

    expect(find.text('Food cash'), findsOneWidget);
    expect(figure(t, 'p1'), '185 EGP');
    expect(find.text('You collect'), findsNothing);
    expect(
      find.text(
        'Delivery fee to the company 31.25 EGP, collected with the first part delivered.',
      ),
      findsOneWidget,
    );
  });
}
