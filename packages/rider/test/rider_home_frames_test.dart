import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_history.dart';
import 'support/fake_orders.dart';
import 'support/fake_statement.dart';

/// The three tabs of the rider home at 320 wide: what a rider sees when he taps
/// Live, Money and History, and the money tab again in Arabic at text scale 1.3
/// where the three columns are tightest.
///
/// These are frames for a person to look at, not a gate: the run is behind its
/// own define and ci.yml does not pass it.
const _frames = bool.fromEnvironment('RIDER_HOME_FRAMES');

void main() {
  setUpAll(loadBrandFonts);

  final owes = statement(
    balance: 8900,
    collected: 20175,
    earned: 1275,
    handedIn: 10000,
    rows: [
      ledgerRow(
        id: 5,
        kind: RiderLedgerKind.handedIn,
        amount: -10000,
        at: DateTime(2026, 12, 5, 19, 5),
      ),
      ledgerRow(
        id: 4,
        amount: 6250,
        code: 'MK-4471',
        collected: 6250,
        earned: 0,
        net: 6250,
        at: DateTime(2026, 12, 5, 18, 40),
      ),
      ledgerRow(
        id: 2,
        kind: RiderLedgerKind.earning,
        amount: -1275,
        code: 'MK-4462',
        collected: 9125,
        earned: 1275,
        net: 7850,
        at: DateTime(2026, 12, 5, 16, 2),
      ),
      ledgerRow(
        id: 1,
        amount: 9125,
        code: 'MK-4462',
        collected: 9125,
        earned: 1275,
        net: 7850,
        at: DateTime(2026, 12, 5, 15, 30),
      ),
    ],
  );

  Future<void> home(WidgetTester t, Locale locale, double scale) => pumpRider(
    t,
    RiderHomeScreen(
      orders: FakeOrders([
        payload(
          [card(status: 'on_the_way'), card(id: 'p2', number: 'MK-4822')],
          hasActivePart: true,
        ),
      ]),
      onSignOut: () {},
      statements: FakeStatement(first: owes),
      history: FakeHistory(
        first: page([
          entry(id: 9, code: 'MK-4471', at: DateTime(2026, 12, 5, 18, 40)),
          entry(
            id: 8,
            code: 'MK-4468',
            status: 'cancelled',
            at: DateTime(2026, 12, 5, 17, 15),
          ),
          entry(id: 7, code: 'MK-4462', at: DateTime(2026, 12, 5, 15, 30)),
        ]),
      ),
    ),
    locale: locale,
    scale: scale,
    width: 320,
    height: 568,
    banner: false,
  );

  for (final (name, locale, scale, tab) in [
    ('live_en_320', const Locale('en'), 1.0, 'Live'),
    ('money_en_320', const Locale('en'), 1.0, 'Money'),
    ('history_en_320', const Locale('en'), 1.0, 'History'),
    ('live_ar_320', const Locale('ar'), 1.0, 'الطلبات'),
    ('money_ar_320', const Locale('ar'), 1.0, 'فلوسي'),
    ('money_ar_320_1_3', const Locale('ar'), 1.3, 'فلوسي'),
    ('history_ar_320', const Locale('ar'), 1.0, 'السجل'),
  ]) {
    testWidgets('home $name', (t) async {
      await home(t, locale, scale);
      await t.pumpAndSettle();
      if (tab != 'Live' && tab != 'الطلبات') {
        await t.tap(find.text(tab));
        await t.pumpAndSettle();
      }
      await expectLater(
        find.byType(RiderHomeScreen),
        matchesGoldenFile('goldens/rider_home_$name.png'),
      );
      frameRan('home $name');
    }, skip: !_frames);
  }
}
