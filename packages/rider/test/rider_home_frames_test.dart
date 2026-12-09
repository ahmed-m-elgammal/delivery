import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
// the day's statement only: done_day also names a paged fixture `page`, which
// fake_history already owns here
import 'support/done_day.dart' show owes;
import 'support/fake_account.dart';
import 'support/fake_history.dart';
import 'support/fake_orders.dart';
import 'support/fake_statement.dart';

/// The three tabs of the rider home at 320 wide: what a rider sees when he taps
/// Live, Money and History, and the money tab again in Arabic at text scale 1.3
/// where the three columns are tightest.
///
/// The day is done_day.dart's, the same one the money frames use, so a frame
/// here and a frame there cannot show one order at two times or one order
/// earning in one and cancelled in the other.
///
/// These are frames for a person to look at, not a gate: the run is behind its
/// own define and ci.yml does not pass it.
const _frames = bool.fromEnvironment('RIDER_HOME_FRAMES');

void main() {
  setUpAll(loadBrandFonts);

  Future<void> home(
    WidgetTester t,
    Locale locale,
    double scale, {
    RiderStatementRepository? statements,
    List<Map<String, dynamic>>? openBags,
  }) => pumpRider(
    t,
    RiderHomeScreen(
      orders: FakeOrders([
        payload(
          openBags ??
              [card(status: 'on_the_way'), card(id: 'p2', number: 'MK-4822')],
          hasActivePart: true,
        ),
      ]),
      onSignOut: () {},
      // the account seam, so the presence pill is in the frame: without it the
      // header is not built and every frame Ali saw was missing a control that
      // sits on the screen in the app
      services: servicesFor(FakeAccount(online: true)),
      statements: statements ?? FakeStatement(first: owes),
      history: FakeHistory(
        first: page([
          // the same three orders the money tab lists, at the same times, plus
          // one cancelled order that moved no money at all
          entry(id: 9, code: 'MK-4471', at: DateTime(2026, 12, 5, 18, 40)),
          entry(id: 8, code: 'MK-4468', at: DateTime(2026, 12, 5, 17, 15)),
          entry(id: 7, code: 'MK-4462', at: DateTime(2026, 12, 5, 15, 30)),
          entry(
            id: 6,
            code: 'MK-4459',
            status: 'cancelled',
            at: DateTime(2026, 12, 5, 14, 20),
          ),
        ]),
      ),
    ),
    locale: locale,
    scale: scale,
    width: 320,
    height: 568,
    banner: false,
  );

  /// An order whose cash is in and whose second bag is still with him: the
  /// state a rider is in for most of a working day. 0147 sends no end for it, so
  /// the line carries its code and no time and sits under the day the cash came
  /// in, beside a finished order that keeps its own time.
  RiderStatement liveMoney() => statement(
    balance: 26625,
    rows: [
      ledgerRow(
        id: 22,
        amount: 21625,
        code: 'MK-4480',
        orderId: '00000000-0000-4000-8000-000000004480',
        collected: 21625,
        earned: 0,
        net: 21625,
        at: DateTime(2026, 12, 5, 16, 5),
      ),
      ledgerRow(
        id: 21,
        kind: RiderLedgerKind.earning,
        amount: -1250,
        code: 'MK-4471',
        orderId: '00000000-0000-4000-8000-000000004471',
        collected: 6250,
        earned: 1250,
        net: 5000,
        at: DateTime(2026, 12, 5, 18, 40),
        endedAt: DateTime(2026, 12, 5, 18, 40),
      ),
      ledgerRow(
        id: 20,
        amount: 6250,
        code: 'MK-4471',
        orderId: '00000000-0000-4000-8000-000000004471',
        collected: 6250,
        earned: 1250,
        net: 5000,
        at: DateTime(2026, 12, 5, 18, 40),
        endedAt: DateTime(2026, 12, 5, 18, 40),
      ),
    ],
  );

  for (final (name, locale, tab) in [
    ('money_live_en_320', const Locale('en'), 'Money'),
    ('money_live_ar_320', const Locale('ar'), 'فلوسي'),
  ]) {
    testWidgets('home $name', (t) async {
      await home(
        t,
        locale,
        1.0,
        statements: FakeStatement(first: liveMoney()),
      );
      await t.pumpAndSettle();
      await t.tap(find.text(tab));
      await t.pumpAndSettle();
      await expectLater(
        find.byType(RiderHomeScreen),
        matchesGoldenFile('goldens/rider_home_$name.png'),
      );
      frameRan('home $name');
    }, skip: !_frames);
  }

  /// One order, two shops, two bags at two steps: the shape 0161 exists for.
  /// Nothing else in the frame set showed it, so the grouping was asserted in a
  /// test and never seen by a person.
  for (final (name, locale) in [
    ('live_two_pickups_en_320', const Locale('en')),
    ('live_two_pickups_ar_320', const Locale('ar')),
  ]) {
    testWidgets('home $name', (t) async {
      await home(
        t,
        locale,
        1.0,
        openBags: [
          card(
            status: 'picked_up',
            orderId: 'o-1',
            orderStatus: 'ready',
            orderCash: 9125,
          ),
          card(
            id: 'p2',
            status: 'ready',
            orderId: 'o-1',
            orderStatus: 'ready',
            orderCash: 9125,
            cash: 5000,
            vendorEn: 'Noor Market',
            vendorAr: 'بقالة النور',
            branchName: 'Zamalek',
            branchAddress: '12 26 July St',
          ),
        ],
      );
      await t.pumpAndSettle();
      await expectLater(
        find.byType(RiderHomeScreen),
        matchesGoldenFile('goldens/rider_home_$name.png'),
      );
      frameRan('home $name');
    }, skip: !_frames);
  }

  for (final (name, locale, scale, tab) in [
    ('live_en_320', const Locale('en'), 1.0, 'Live'),
    ('money_en_320', const Locale('en'), 1.0, 'Money'),
    ('money_en_320_1_3', const Locale('en'), 1.3, 'Money'),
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
