import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// Every figure on the job card is one bag's own, printed on that bag's row.
///
/// The ledger pays a bag's items minus discounts at that delivery and puts the
/// order's one fee on the first bag delivered (0028:213-224). So a bag's own
/// `cash_to_collect_piasters` is what that delivery pays and may be called
/// "You collect"; where the server sends none (0157 nulls it while another bag
/// of the order is open) the row prints that bag's food cash as "Food cash".
/// The card carries no money of its own: with two bags the rider may take both
/// to one door or one now and one later, so any single total is wrong in one of
/// those. The order's `order_cash_piasters` is never printed, and nothing is
/// summed here.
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
      .widget<Text>(find.byKey(Key('rider_part_cash_$partId')))
      .data!;

  testWidgets('both bags open: each row its own food cash, no card total', (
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

    expect(find.text('Food cash'), findsNWidgets(2));
    expect(find.text('You collect'), findsNothing);
    expect(figure(t, 'p1'), '185 EGP');
    expect(figure(t, 'p2'), '50 EGP');
    // the order's aggregate is nowhere on the card, in any shape
    expect(find.text('91.25 EGP'), findsNothing);
    expect(find.text('216.25 EGP'), findsNothing);
    expect(find.text('81.25 EGP'), findsNothing);
    // the fee is still to come, so the card says where it goes, once
    expect(
      find.text(
        'Delivery fee to the company 31.25 EGP, collected with the first part delivered.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('one bag open, another part in flight: its row and the fee line', (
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
    expect(find.text('You collect'), findsNothing);
    expect(figure(t, 'p1'), '50 EGP');
    expect(find.text('91.25 EGP'), findsNothing);
    expect(
      find.text(
        'Delivery fee to the company 31.25 EGP, collected with the first part delivered.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('first bag delivered, second still out: its own door figure', (
    t,
  ) async {
    // the server sends only the open bag now, and the fee went with the first
    // delivery, so this bag's own figure is what that delivery pays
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
    expect(figure(t, 'p1'), '50 EGP');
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
    // this row's figure carries the fee, so the line names the fee and does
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
    expect(find.text('You collect'), findsNothing);
    expect(figure(t, 'p1'), '185 EGP');
    expect(
      find.text(
        'Delivery fee to the company 31.25 EGP, collected with the first part delivered.',
      ),
      findsOneWidget,
    );
  });
}
