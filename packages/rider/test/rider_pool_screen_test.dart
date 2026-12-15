import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/fake_orders.dart';
import 'support/fake_pool.dart';

void main() {
  Widget host(Widget child, Locale l) => MaterialApp(
    locale: l,
    theme: brandTestTheme(),
    localizationsDelegates: RiderLocalizations.localizationsDelegates,
    supportedLocales: RiderLocalizations.supportedLocales,
    home: child,
  );

  Future<void> show(WidgetTester t, FakePool pool, Locale l,
      {Future<void> Function()? onClaimed}) async {
    await t.pumpWidget(host(
      Scaffold(
        body: SingleChildScrollView(
          child: RiderPoolSection(pool: pool, onClaimed: onClaimed ?? () async {}),
        ),
      ),
      l,
    ));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('a card shows vendor, distance, bag and cash, no customer', (t) async {
    await show(t, FakePool([poolPayload()]), const Locale('en'));
    expect(find.text('Nile Grill'), findsOneWidget);
    expect(find.text('1.3 km away'), findsOneWidget);
    expect(find.textContaining('2 items'), findsOneWidget);
    // 131.25 EGP is poolCollectPiasters, the same 13125 piasters
    // supabase/tests/0109_rider_claim_pool.sql asserts for this order.
    expect(find.text('131.25 EGP'), findsOneWidget);
    expect(find.text('Take this order'), findsOneWidget);
    expect(find.textContaining('Mona'), findsNothing);
    expect(find.textContaining('+201000000002'), findsNothing);
    expect(find.textContaining('12 Street 9'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the fee is inside the cash figure, to the piaster', (t) async {
    await show(
      t,
      FakePool([
        poolPayload(orders: [
          poolCard(
            id: 'o2',
            foodCash: poolOnePiasterFood,
            fee: poolOnePiasterFee,
          ),
        ]),
      ]),
      const Locale('en'),
    );
    // 40.01 EGP is poolOnePiasterCollect, the same 4001 piasters
    // supabase/tests/0109_rider_claim_pool_edges.sql asserts for that order.
    // A card that dropped the fee would print 40.00, which is why the fee here
    // is a single piaster rather than a round one.
    expect(find.text('40.01 EGP'), findsOneWidget);
    expect(find.text('40.00 EGP'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a two-vendor order is one card naming both vendors', (t) async {
    await show(
      t,
      FakePool([
        poolPayload(orders: [
          poolCard(vendors: [poolVendor(), poolVendor(en: 'Cairo Sweets')]),
        ]),
      ]),
      const Locale('en'),
    );
    expect(find.text('Take this order'), findsOneWidget);
    expect(find.text('Nile Grill'), findsOneWidget);
    expect(find.text('Cairo Sweets'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a rider at the cap is told before the tap', (t) async {
    final pool = FakePool([poolPayload(active: 1, max: 1)]);
    await show(t, pool, const Locale('en'));
    expect(find.byKey(const Key('rider_pool_at_cap')), findsOneWidget);
    await t.tap(find.byKey(const Key('rider_pool_claim_o1')), warnIfMissed: false);
    await t.pump();
    expect(pool.claimed, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a claim takes the order and tells the home to re-read', (t) async {
    var n = 0;
    final pool = FakePool([poolPayload()]);
    await show(t, pool, const Locale('en'), onClaimed: () async => n++);
    await t.tap(find.byKey(const Key('rider_pool_claim_o1')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(pool.claimed, ['o1']);
    expect(n, 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a taken order says so', (t) async {
    final pool = FakePool([poolPayload()])..claimThrows = const PoolTakenException();
    await show(t, pool, const Locale('en'));
    await t.tap(find.byKey(const Key('rider_pool_claim_o1')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Another rider took this order.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Arabic shows the Arabic vendor and button', (t) async {
    await show(t, FakePool([poolPayload()]), const Locale('ar'));
    expect(find.text('مطعم النيل'), findsOneWidget);
    expect(find.text('خد الطلب ده'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a rider with no shift is told to start one', (t) async {
    await show(t, FakePool([poolPayload(online: false, orders: [])]), const Locale('en'));
    expect(find.text('Start a shift to see open orders'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the home shows the pool with nothing assigned', (t) async {
    await t.pumpWidget(host(
      RiderHomeScreen(
        orders: FakeOrders([payload(const [], hasActivePart: false)]),
        pool: FakePool([poolPayload()]),
        onSignOut: () {},
      ),
      const Locale('en'),
    ));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('rider_pool_card_o1')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
