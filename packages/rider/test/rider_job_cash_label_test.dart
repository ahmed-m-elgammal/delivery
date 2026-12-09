import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';

/// The ledger pays the rider a bag's items minus discounts at that door, and
/// puts the order's one delivery fee on the first bag delivered (0028). So the
/// card may only say "You collect" a figure the ledger will actually pay at
/// that door. This pins what it says in each of the four states a job can be
/// in, by the exact strings.
void main() {
  Future<void> pump(WidgetTester t, List<Map<String, dynamic>> bags) async {
    final order = groupIntoJobs([
      for (final json in bags) RiderOrder.fromJson(json),
    ]).single;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: brandTestTheme(),
        localizationsDelegates: RiderLocalizations.localizationsDelegates,
        supportedLocales: RiderLocalizations.supportedLocales,
        home: Scaffold(
          body: RiderJobCard(job: order, now: DateTime(2026, 12, 5, 10)),
        ),
      ),
    );
    await t.pump();
  }

  String figure(WidgetTester t, String partId) => t
      .widget<Text>(find.byKey(Key('rider_job_cash_$partId')))
      .data!;

  testWidgets('both bags open: the order cash, never "You collect"', (
    t,
  ) async {
    // 0157 sends null cash_to_collect_piasters while another delivery bag is
    // open, and 0161 sends the order figure: 1000 + 5000 + the 3125 fee
    await pump(t, [
      card(id: 'p1', status: 'ready', orderId: 'o-1', orderCash: 9125),
      card(id: 'p2', status: 'preparing', orderId: 'o-1', orderCash: 9125),
    ]);

    expect(find.text('Order cash'), findsOneWidget);
    expect(figure(t, 'o-1'), '91.25 EGP');
    expect(find.text('You collect'), findsNothing);
    // the fee is still to come, so the card says where it goes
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
        id: 'p2',
        status: 'ready',
        orderId: 'o-1',
        cash: 5000,
        feeCollected: true,
        orderCash: 5000,
      ),
    ]);

    expect(find.text('You collect'), findsOneWidget);
    expect(figure(t, 'o-1'), '50 EGP');
    expect(find.text('Order cash'), findsNothing);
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
    expect(find.text('Order cash'), findsNothing);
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
    expect(find.byKey(const Key('rider_job_fee_with_first')), findsOneWidget);
  });

  testWidgets('no figure the server sent: no money, but the fee line stays', (
    t,
  ) async {
    await pump(t, [
      card(id: 'p1', status: 'ready', orderId: 'o-1', totalUnknown: true),
      card(id: 'p2', status: 'ready', orderId: 'o-1', totalUnknown: true),
    ]);

    expect(find.text('You collect'), findsNothing);
    expect(find.text('Order cash'), findsNothing);
    expect(find.text('Food cash'), findsNothing);
    expect(find.byKey(const Key('rider_job_fee_with_first')), findsOneWidget);
  });
}
