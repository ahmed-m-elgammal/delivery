import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';
import 'package:rider/src/presentation/rider_ledger_tile.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';

/// What the earnings screen prints, pinned to what the database actually
/// answered.
///
/// The payloads below are not written by hand: they are `rider_statement()`
/// verbatim from a real database after
/// `supabase/tests/0147_rider_earnings_end_to_end.sql` drove an order through
/// delivery, handed the cash in, credited one more delivery and paid it out.
/// That order was two vendors (20000 + 5000 items), fee 3125, commission 20
/// percent, so the rider carried 23125 + 5000 of the customers' cash and was
/// credited 2500 for the fee: 25625 piasters to hand over.
///
/// So the screen owes the rider exactly this, and the amounts are spelled out
/// here as text: 256.25 to hand over, then 25.00 owed to him, then square. A
/// change in units, in sign or in a rounding rule on either side of the wire
/// has to fail one of these two files, and they name each other. Wording is
/// the one thing read from the app's own strings instead of written here: the
/// copy is Ali's to change, the money is not.
const _delivered = r'''
{"rows": [{"id": 6, "note": null, "amount": 5000, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001"}, {"id": 3, "note": null, "amount": -2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "rider_earning", "order_code": "MK-000001"}, {"id": 2, "note": null, "amount": 23125, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001"}], "earned": 2500, "balance": 25625, "paid_out": 0, "collected": 28125, "handed_in": 0, "is_online": true}
''';

/// The cash handed in, then one more delivery credited with no cash against
/// it, so the company owes him: balance is negative and the screen must say so
/// in words, not with a minus in front of a figure.
const _owed = r'''
{"rows": [{"id": 8, "note": "a delivery credited after the hand-in", "amount": -2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "rider_earning", "order_code": null}, {"id": 7, "note": null, "amount": -25625, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "settlement", "order_code": null}, {"id": 6, "note": null, "amount": 5000, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001"}, {"id": 3, "note": null, "amount": -2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "rider_earning", "order_code": "MK-000001"}, {"id": 2, "note": null, "amount": 23125, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001"}], "earned": 5000, "balance": -2500, "paid_out": 0, "collected": 28125, "handed_in": 25625, "is_online": true}
''';

/// And the payout that closes it: a positive settlement, which is money out to
/// him, not a hand-in.
const _settled = r'''
{"rows": [{"id": 9, "note": null, "amount": 2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "settlement", "order_code": null}, {"id": 8, "note": "a delivery credited after the hand-in", "amount": -2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "rider_earning", "order_code": null}, {"id": 7, "note": null, "amount": -25625, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "settlement", "order_code": null}, {"id": 6, "note": null, "amount": 5000, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001"}, {"id": 3, "note": null, "amount": -2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "rider_earning", "order_code": "MK-000001"}, {"id": 2, "note": null, "amount": 23125, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001"}], "earned": 5000, "balance": 0, "paid_out": 2500, "collected": 28125, "handed_in": 25625, "is_online": true}
''';

/// A statement from the payload, through the real parser, so a renamed or
/// re-typed field fails here the way it would in the app.
class _FromJson implements RiderStatementRepository {
  _FromJson(this.payload);

  final String payload;

  @override
  Future<RiderStatement> load({int limit = 20, int? before}) async =>
      RiderStatement.fromJson(jsonDecode(payload) as Map<String, dynamic>);
}

Future<void> _pump(
  WidgetTester t,
  String payload, {
  Locale locale = const Locale('en'),
}) => pumpRider(
  t,
  Scaffold(body: RiderDoneView(statements: _FromJson(payload))),
  locale: locale,
);

RiderLocalizations _l10n(WidgetTester t) => l10nOf(t, RiderDoneView);

String _balance(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('rider_done_balance'))).data!;

/// The amount printed inside one row, read by its shape and not by its
/// position in the tile. The old journey test took the last text in the tile,
/// which was the amount only until a layout change moved the date under it.
String _rowAmount(WidgetTester t, RiderLedgerTile tile) {
  final texts = t
      .widgetList<Text>(
        find.descendant(of: find.byWidget(tile), matching: find.byType(Text)),
      )
      .map((w) => w.data)
      .whereType<String>();
  final money = texts.where((s) => RegExp(r'^-?[0-9][0-9.]* \S+$').hasMatch(s));
  expect(
    money.length,
    1,
    reason: 'one amount per row, found by shape: ${texts.toList()}',
  );
  return money.single.split(' ').first;
}

/// Every amount the screen prints in a row, in the order the rows appear.
List<String> _rowAmounts(WidgetTester t) => [
  for (final tile in t.widgetList<RiderLedgerTile>(
    find.byType(RiderLedgerTile),
  ))
    _rowAmount(t, tile),
];

/// The signed sum of what the rows actually print, using the same sign rules
/// the ledger uses: cash and a payout add to what he owes, an earning and a
/// hand-in take away from it.
int _printedBalance(WidgetTester t) {
  var total = 0;
  for (final tile in t.widgetList<RiderLedgerTile>(
    find.byType(RiderLedgerTile),
  )) {
    final amount = (double.parse(_rowAmount(t, tile)) * 100).round();
    total += switch (tile.row.kind) {
      RiderLedgerKind.cashCollected => amount,
      RiderLedgerKind.paidOut => amount,
      RiderLedgerKind.earning => -amount,
      RiderLedgerKind.handedIn => -amount,
      RiderLedgerKind.other => 0,
    };
  }
  return total;
}

void main() {
  setUpAll(loadBrandFonts);

  testWidgets('the figure is the balance the ledger reported', (t) async {
    await _pump(t, _delivered);
    final l10n = _l10n(t);
    expect(_balance(t), '256.25');
    expect(find.text(l10n.riderDoneCurrency), findsOneWidget);
    // positive balance means he holds the company's cash
    expect(find.text(l10n.riderDoneSignOwe), findsOneWidget);
    expect(find.text(l10n.riderDoneSignOwed), findsNothing);
  });

  testWidgets('every row prints the ledger amount as a magnitude', (t) async {
    await _pump(t, _delivered);
    final l10n = _l10n(t);
    // 23125 and 5000 of cash, and the 2500 he was credited
    expect(_rowAmounts(t), ['50', '25', '231.25']);
    // the sign is the tag's job, never a minus in the amount
    expect(_rowAmounts(t).any((a) => a.startsWith('-')), isFalse);
    expect(find.text(l10n.riderDoneRowCollected), findsNWidgets(2));
    expect(find.text(l10n.riderDoneRowEarning), findsOneWidget);
    expect(find.text(l10n.riderDoneTagEarning), findsOneWidget);
    expect(find.text(l10n.riderDoneTagUp), findsNWidgets(2));
  });

  testWidgets('the rows on screen add up to the figure on screen', (
    t,
  ) async {
    await _pump(t, _delivered);
    expect((double.parse(_balance(t)) * 100).round(), 25625);
    expect(_printedBalance(t), 25625);
  });

  testWidgets('a company that owes him reads as owed, never as a minus', (
    t,
  ) async {
    await _pump(t, _owed);
    final l10n = _l10n(t);
    // -2500 piasters: the company owes him 25.00, and the figure is the
    // magnitude with the direction in words beside it
    expect(_balance(t), '25');
    expect(_balance(t).startsWith('-'), isFalse);
    expect(find.text(l10n.riderDoneSignOwed), findsOneWidget);
    expect(find.text(l10n.riderDoneSignOwe), findsNothing);
    expect(_printedBalance(t), -2500);
  });

  testWidgets('a hand-in and a payout read as two different rows', (t) async {
    await _pump(t, _settled);
    final l10n = _l10n(t);
    expect(_balance(t), '0');
    expect(find.text(l10n.riderDoneSignZero), findsOneWidget);
    // newest first: the payout, the credit, the hand-in, then the deliveries
    expect(_rowAmounts(t), ['25', '25', '256.25', '50', '25', '231.25']);
    expect(find.text(l10n.riderDoneRowPayout), findsOneWidget);
    expect(find.text(l10n.riderDoneRowSettlement), findsOneWidget);
    expect(find.text(l10n.riderDoneTagCompanyDown), findsOneWidget);
    expect(_printedBalance(t), 0);
  });

  testWidgets('the same figures in Arabic, in Arabic words', (t) async {
    await _pump(t, _delivered, locale: const Locale('ar'));
    final l10n = _l10n(t);
    expect(_balance(t), '256.25');
    expect(find.text(l10n.riderDoneCurrency), findsOneWidget);
    expect(find.text(l10n.riderDoneSignOwe), findsOneWidget);
    expect(_rowAmounts(t), ['50', '25', '231.25']);
    expect(find.text(l10n.riderDoneRowCollected), findsNWidgets(2));
    expect(find.text(l10n.riderDoneRowEarning), findsOneWidget);
    expect(_printedBalance(t), 25625);
  });

  test('every payload keeps the identity the balance is built on', () {
    // balance = collected - earned - handed_in + paid_out, on the server's own
    // figures. The screen prints balance and never derives it, so this is the
    // one place the identity is written down on the app side: a payload that
    // breaks it is a database bug, and a screen that "fixes" it is a second bug.
    for (final payload in [_delivered, _owed, _settled]) {
      final s = RiderStatement.fromJson(
        jsonDecode(payload) as Map<String, dynamic>,
      );
      expect(
        s.balancePiasters,
        s.collectedPiasters -
            s.earnedPiasters -
            s.handedInPiasters +
            s.paidOutPiasters,
        reason: 'balance is collected - earned - handed_in + paid_out',
      );
    }
  });

  test('the money formatter is piasters, and prints the database numbers', () {
    // The one place the unit is decided. 25625 piasters is 256 pounds and 25
    // piasters, not 256.25 piasters and not 25625 pounds.
    expect(AppNumberFormat.egpFromPiasters(25625, 'en'), '256.25');
    expect(AppNumberFormat.egpFromPiasters(23125, 'en'), '231.25');
    expect(AppNumberFormat.egpFromPiasters(5000, 'en'), '50');
    expect(AppNumberFormat.egpFromPiasters(2500, 'en'), '25');
    expect(AppNumberFormat.egpFromPiasters(1, 'en'), '0.01');
    expect(AppNumberFormat.egpFromPiasters(25625, 'ar'), '256.25');
  });
}
