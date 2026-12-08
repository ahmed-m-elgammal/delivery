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
                orderId: 1000 + i,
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
              orderId: 4480,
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
              orderId: 4471,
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
