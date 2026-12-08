import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';

import 'support/account_harness.dart';
import 'support/fake_statement.dart';

/// The two states of the money list that a rider meets every working day and
/// that a frame cannot keep proving on its own: the column words while the list
/// is scrolled, and an order that has no end yet.
void main() {
  Future<void> pump(WidgetTester t, RiderStatementRepository statements) =>
      pumpRider(
        t,
        Scaffold(body: RiderDoneView(statements: statements)),
      );

  testWidgets('the column words stay put while the list scrolls', (t) async {
    await pump(
      t,
      FakeStatement(
        first: statement(
          rows: [
            for (var i = 12; i >= 1; i--)
              ledgerRow(
                id: i,
                kind: RiderLedgerKind.earning,
                amount: -1200,
                code: 'MK-100$i',
                orderId: '00000000-0000-4000-8000-00000000010$i',
                at: DateTime(2026, 12, 5, 20, i),
              ),
          ],
        ),
      ),
    );
    final l10n = RiderLocalizations.of(t.element(find.byType(RiderDoneView)));
    expect(find.text(l10n.riderDoneColCollected), findsOneWidget);

    await t.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await t.pumpAndSettle();

    // six rows down, the words still say which column is which: the heading row
    // is pinned, so it does not scroll away with the balance
    expect(find.text(l10n.riderDoneColCollected), findsOneWidget);
    expect(find.text(l10n.riderDoneColEarned), findsOneWidget);
    expect(find.text(l10n.riderDoneColOwes), findsOneWidget);
    expect(t.getRect(find.text(l10n.riderDoneColCollected)).top, lessThan(200));
  });

  testWidgets('a payload with a real order_id parses and keys on it', (t) async {
    // order_id is a uuid, so the statement sends it as a JSON string, and two
    // rows of one order have to collapse into one line. Every fixture in the
    // repo predated the field, so a cast to a number sat here undetected: this
    // payload is the server's own shape, and it is the one that catches it.
    const uuid = '9f1c0d3e-4b2a-4c1f-9d77-2b6f5a1e8c40';
    final payload = {
      'balance': 26625,
      'earned': 1250,
      'collected': 27875,
      'handed_in': 0,
      'paid_out': 0,
      'is_online': true,
      'rows': [
        {
          'id': 22,
          'entry_type': 'cash_collected',
          'amount': 21625,
          'note': null,
          'created_at': '2026-12-05T16:05:00+02:00',
          'order_id': uuid,
          'order_code': 'MK-4480',
          'collected': 21625,
          'earned': 0,
          'net': 21625,
          'ended_at': null,
        },
        {
          'id': 21,
          'entry_type': 'rider_earning',
          'amount': -1250,
          'note': null,
          'created_at': '2026-12-05T18:40:00+02:00',
          'order_id': uuid,
          'order_code': 'MK-4480',
          'collected': 21625,
          'earned': 0,
          'net': 21625,
          'ended_at': null,
        },
      ],
    };
    final parsed = RiderStatement.fromJson(payload);
    expect(parsed.rows.first.orderId, uuid);
    await pump(t, FakeStatement(first: parsed));
    // one order, one line: the two rows key on the same uuid
    expect(find.textContaining('MK-4480'), findsOneWidget);
  });

  testWidgets('a live order carries its code and no time', (t) async {
    await pump(
      t,
      FakeStatement(
        first: statement(
          rows: [
            ledgerRow(
              id: 2,
              amount: 21625,
              code: 'MK-4480',
              orderId: '00000000-0000-4000-8000-000000004480',
              collected: 21625,
              earned: 0,
              net: 21625,
              at: DateTime(2026, 12, 5, 16, 5),
            ),
            ledgerRow(
              id: 1,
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
          ],
        ),
      ),
    );
    // the live order has no end, so its line has no time to move when the
    // second bag lands; it still sits under the day its cash came in
    expect(find.textContaining('MK-4480'), findsOneWidget);
    expect(find.textContaining('4:05'), findsNothing);
    expect(find.text('5 Dec'), findsOneWidget);
    // the finished order beside it keeps the time it ended at
    expect(find.textContaining('6:40'), findsOneWidget);
  });
}
