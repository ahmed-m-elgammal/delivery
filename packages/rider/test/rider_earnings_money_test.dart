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
{"rows": [{"id": 6, "note": null, "amount": 5000, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625}, {"id": 3, "note": null, "amount": -2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "rider_earning", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625}, {"id": 2, "note": null, "amount": 23125, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625}], "earned": 2500, "balance": 25625, "paid_out": 0, "collected": 28125, "handed_in": 0, "is_online": true}
''';

/// The cash handed in, then one more delivery credited with no cash against
/// it, so the company owes him: balance is negative and the screen must say so
/// in words, not with a minus in front of a figure.
const _owed = r'''
{"rows": [{"id": 8, "note": "a delivery credited after the hand-in", "amount": -2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "rider_earning", "order_code": null, "collected": null, "earned": null, "net": null}, {"id": 7, "note": null, "amount": -25625, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "settlement", "order_code": null, "collected": null, "earned": null, "net": null}, {"id": 6, "note": null, "amount": 5000, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625}, {"id": 3, "note": null, "amount": -2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "rider_earning", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625}, {"id": 2, "note": null, "amount": 23125, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625}], "earned": 5000, "balance": -2500, "paid_out": 0, "collected": 28125, "handed_in": 25625, "is_online": true}
''';

/// And the payout that closes it: a positive settlement, which is money out to
/// him, not a hand-in.
const _settled = r'''
{"rows": [{"id": 9, "note": null, "amount": 2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "settlement", "order_code": null, "collected": null, "earned": null, "net": null}, {"id": 8, "note": "a delivery credited after the hand-in", "amount": -2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "rider_earning", "order_code": null, "collected": null, "earned": null, "net": null}, {"id": 7, "note": null, "amount": -25625, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "settlement", "order_code": null, "collected": null, "earned": null, "net": null}, {"id": 6, "note": null, "amount": 5000, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625}, {"id": 3, "note": null, "amount": -2500, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "rider_earning", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625}, {"id": 2, "note": null, "amount": 23125, "created_at": "2026-12-08T04:28:31.673942+02:00", "entry_type": "cash_collected", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625}], "earned": 5000, "balance": 0, "paid_out": 2500, "collected": 28125, "handed_in": 25625, "is_online": true}
''';

/// One order whose earning landed at 4:02 PM for a delivery that ended at
/// 3:30 PM, and the hand-in after it. The line is the order, so it is dated by
/// the delivery - the instant the history tab prints for the same order (0148)
/// - and not by the row that happened to be written last.
///
/// ended_at is spelled out here rather than captured: the three payloads above
/// were read out of a database before 0147 carried it, and the SQL side of it
/// is 106's job, not this file's.
const _dated = r'''
{"rows": [{"id": 9, "note": null, "amount": -25625, "created_at": "2026-12-05T19:05:00+02:00", "entry_type": "settlement", "order_code": null, "collected": null, "earned": null, "net": null, "ended_at": null}, {"id": 3, "note": null, "amount": -2500, "created_at": "2026-12-05T16:02:00+02:00", "entry_type": "rider_earning", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625, "ended_at": "2026-12-05T15:30:00+02:00"}, {"id": 2, "note": null, "amount": 28125, "created_at": "2026-12-05T15:30:00+02:00", "entry_type": "cash_collected", "order_code": "MK-000001", "collected": 28125, "earned": 2500, "net": 25625, "ended_at": "2026-12-05T15:30:00+02:00"}], "earned": 2500, "balance": 0, "paid_out": 0, "collected": 28125, "handed_in": 25625, "is_online": true}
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

/// The three figures a row prints, read by key and never by position: the
/// screen puts the order's collected, earned and what it leaves him owing in
/// three cells, and a row that belongs to no order fills only the last one.
({String? collected, String? earned, String owes}) _figures(
  WidgetTester t,
  RiderLedgerTile tile,
) {
  String? read(String key) {
    final finder = find.descendant(
      of: find.byWidget(tile),
      matching: find.byKey(Key(key)),
    );
    if (finder.evaluate().isEmpty) return null;
    return t.widget<Text>(finder).data;
  }

  final owes = read('rider_ledger_amount_${tile.row.id}');
  expect(owes, isNotNull, reason: 'every row prints one figure of its own');
  return (
    collected: read('rider_ledger_collected_${tile.row.id}'),
    earned: read('rider_ledger_earned_${tile.row.id}'),
    owes: owes!,
  );
}

/// Every row on screen, newest first.
List<RiderLedgerTile> _tiles(WidgetTester t) =>
    t.widgetList<RiderLedgerTile>(find.byType(RiderLedgerTile)).toList();

/// The piasters a printed figure says, sign included. The Owes column carries
/// the line's effect on the balance: a credit prints with a minus, a payout
/// with a plus, an order's own net bare. Nothing here re-applies a direction
/// the screen already printed.
int _signed(String text) {
  final negative = text.startsWith('\u2212') || text.startsWith('-');
  final digits = text.replaceAll(RegExp(r'[^0-9.]'), '');
  final piasters = (double.parse(digits) * 100).round();
  return negative ? -piasters : piasters;
}

/// What the rows on screen say the balance is: each order's net once (its rows
/// repeat it), plus every row that is not an order at its own signed amount.
///
/// This is the same identity the server holds (0147): the per-order figures
/// plus the settlements are the balance. A screen that printed a different sum
/// from the figure above it would be telling the rider two things at once.
int _printedBalance(WidgetTester t) {
  var total = 0;
  final seen = <String>{};
  for (final tile in _tiles(t)) {
    final owes = _signed(_figures(t, tile).owes);
    final code = tile.row.orderCode;
    if (code != null) {
      if (seen.add(code)) total += owes;
      continue;
    }
    total += owes;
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

  testWidgets('an order prints once, with its three figures', (t) async {
    await _pump(t, _delivered);
    final l10n = _l10n(t);
    // three ledger rows on one order, and one line on screen: the order
    final tiles = _tiles(t);
    expect(tiles.length, 1);
    final f = _figures(t, tiles.single);
    // 23125 and 5000 of cash he took, the 2500 the fee earned him, and the
    // 25625 the order leaves him owing
    expect(f.collected, '281.25');
    expect(f.earned, '25');
    expect(f.owes, '256.25');
    // magnitudes, never a minus: what a figure means is the column's word
    for (final v in [f.collected!, f.earned!, f.owes]) {
      expect(v.startsWith('-'), isFalse);
    }
    expect(find.text(l10n.riderDoneColCollected), findsOneWidget);
    expect(find.text(l10n.riderDoneColEarned), findsOneWidget);
    expect(find.text(l10n.riderDoneColOwes), findsOneWidget);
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

  testWidgets('a hand-in and a payout are two different lines', (t) async {
    await _pump(t, _settled);
    final l10n = _l10n(t);
    expect(_balance(t), '0');
    expect(find.text(l10n.riderDoneSignZero), findsOneWidget);
    // newest first: the payout, the credit, the hand-in, then the order, which
    // its three ledger rows print once
    final tiles = _tiles(t);
    expect(tiles.length, 4);
    // the column says what each line does to the balance: the payout adds to
    // what he owes, the credit and the hand-in take it off. A bare 256.25 in
    // that column read as another amount owed, when it was the rider handing
    // the company's cash in.
    expect(_figures(t, tiles[0]).owes, '25');
    expect(_figures(t, tiles[0]).collected, isNull);
    expect(_figures(t, tiles[1]).owes, '\u221225');
    expect(_figures(t, tiles[2]).owes, '\u2212256.25');
    expect(_figures(t, tiles[2]).collected, isNull);
    expect(_figures(t, tiles[3]).collected, '281.25');
    expect(_figures(t, tiles[3]).owes, '256.25');
    expect(find.textContaining(l10n.riderDoneRowPayout), findsOneWidget);
    expect(find.textContaining(l10n.riderDoneRowSettlement), findsOneWidget);
    expect(find.textContaining(l10n.riderDoneRowEarning), findsOneWidget);
    expect(_printedBalance(t), 0);
  });

  testWidgets('an order is dated when it ended, not when the earning landed', (
    t,
  ) async {
    await _pump(t, _dated);
    // The earning row is the newest row of the order, written after a delivery
    // that ended earlier. The line is the order, so it prints the delivery,
    // which is the time the history tab prints for the same order. The two
    // expected strings are read off the payload rather than written here: the
    // payload carries an offset, so a literal "3:30" is only right on a phone
    // set to that zone, and the CI runner is on UTC.
    final rows = RiderStatement.fromJson(
      jsonDecode(_dated) as Map<String, dynamic>,
    ).rows;
    final ended = rows
        .map((r) => r.orderEndedAt)
        .firstWhere((at) => at != null)!;
    // the earning row is the one written after the delivery, and it is the row
    // that used to date the line
    final written = rows
        .firstWhere((r) => r.kind == RiderLedgerKind.earning)
        .createdAt!;
    String printed(DateTime at) =>
        AppDateFormat.time(at, 'en').replaceAll(' ', '\u00A0');
    expect(printed(ended), isNot(printed(written)));
    expect(find.textContaining(printed(ended)), findsOneWidget);
    expect(find.textContaining(printed(written)), findsNothing);
  });

  testWidgets('the same figures in Arabic, in Arabic words', (t) async {
    await _pump(t, _delivered, locale: const Locale('ar'));
    final l10n = _l10n(t);
    expect(_balance(t), '256.25');
    expect(find.text(l10n.riderDoneCurrency), findsOneWidget);
    expect(find.text(l10n.riderDoneSignOwe), findsOneWidget);
    final tiles = _tiles(t);
    expect(tiles.length, 1);
    final f = _figures(t, tiles.single);
    expect(f.collected, '281.25');
    expect(f.earned, '25');
    expect(f.owes, '256.25');
    expect(find.text(l10n.riderDoneColCollected), findsOneWidget);
    expect(find.text(l10n.riderDoneColEarned), findsOneWidget);
    expect(find.text(l10n.riderDoneColOwes), findsOneWidget);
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
