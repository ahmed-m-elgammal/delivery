import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';

import 'support/account_harness.dart';
import 'support/fake_statement.dart';

/// What the Done tab puts on screen, state by state. The money cases are the
/// ones that matter: the figure is the server's, a settlement reads two
/// different ways by its sign, an unknown entry stays neutral, and a failed
/// read never prints a zero.
void main() {
  Future<void> pump(
    WidgetTester t,
    RiderStatementRepository statements, {
    Locale locale = const Locale('en'),
    VoidCallback? onCallSupport,
    int refreshToken = 0,
    Duration freshFor = const Duration(minutes: 1),
  }) => pumpRider(
    t,
    Scaffold(
      body: RiderDoneView(
        statements: statements,
        onCallSupport: onCallSupport,
        refreshToken: refreshToken,
        freshFor: freshFor,
      ),
    ),
    locale: locale,
  );

  testWidgets('a bumped refresh token re-reads a stale statement', (t) async {
    // The tab keeps its state across a switch, so coming back to it is the
    // moment the balance can be out of date: the home bumps this token when the
    // tab becomes visible and when the app resumes. A figure older than the
    // freshness window is read again; the reuse inside the window is pinned in
    // rider_home_cost_test, where the window is the real one.
    //
    // The host rebuilds the same RiderDoneView in the same slot, so its state
    // survives: re-pumping a new tree would only prove that initState runs.
    final repo = FakeStatement(first: statement(balance: 1000));
    final token = ValueNotifier<int>(0);
    await pumpRider(
      t,
      Scaffold(
        body: ValueListenableBuilder<int>(
          valueListenable: token,
          builder: (_, value, _) => RiderDoneView(
            statements: repo,
            refreshToken: value,
            freshFor: Duration.zero,
          ),
        ),
      ),
    );
    expect(repo.calls, [null]);

    token.value = 1;
    await t.pump();
    await t.pump();
    expect(repo.calls, [null, null], reason: 'the tab was shown again');

    token.value = 1;
    await t.pump();
    expect(repo.calls, [
      null,
      null,
    ], reason: 'the same token is not a new show');
    token.dispose();
  });

  testWidgets('a zero balance is a figure and a square sentence, in Arabic', (
    t,
  ) async {
    await pump(
      t,
      FakeStatement(first: statement()),
      locale: const Locale('ar'),
    );
    // the figure and the currency are two widgets beside each other, as the
    // spec draws them, so the Arabic zero reads «0 جنيه» on screen without
    // being built by string concatenation
    expect(find.text('0'), findsOneWidget);
    expect(find.text('جنيه'), findsOneWidget);
    expect(find.text('حسابك متساوي'), findsOneWidget);
    // one short line and nothing under it: the zero subline is gone
    expect(find.textContaining('مفيش عليك'), findsNothing);
  });

  testWidgets('a positive balance says he owes the company', (t) async {
    await pump(t, FakeStatement(first: statement(balance: 15000)));
    expect(find.text('You owe the company'), findsOneWidget);
    expect(find.text('150'), findsOneWidget);
    expect(find.text('EGP'), findsOneWidget);
  });

  testWidgets('a negative balance is the company owing him, shown positive', (
    t,
  ) async {
    await pump(t, FakeStatement(first: statement(balance: -25000)));
    expect(find.text('The company owes you'), findsOneWidget);
    expect(find.text('250'), findsOneWidget);
    expect(
      find.text('-250'),
      findsNothing,
      reason: 'the sentence carries the sign',
    );
    expect(find.text('Call support'), findsNothing);
  });

  testWidgets('the settle line appears only when support can be called', (
    t,
  ) async {
    await pump(
      t,
      FakeStatement(first: statement(balance: -25000)),
      onCallSupport: () {},
    );
    expect(find.text('Call support'), findsOneWidget);
  });

  testWidgets('a rider with company money is told how to hand it in', (
    t,
  ) async {
    await pump(
      t,
      FakeStatement(first: statement(balance: 20000)),
      onCallSupport: () {},
    );
    // one short action, the same words whichever way the money has to go: the
    // rider acts on it, he does not read a sentence about it
    expect(find.text('Call support'), findsOneWidget);
  });

  testWidgets('the hand-in line says the same thing in Arabic', (t) async {
    await pump(
      t,
      FakeStatement(first: statement(balance: 20000)),
      locale: const Locale('ar'),
      onCallSupport: () {},
    );
    expect(find.text('اتصل بالدعم'), findsOneWidget);
  });

  testWidgets('no settle line at all when support cannot be called', (t) async {
    await pump(t, FakeStatement(first: statement(balance: 20000)));
    expect(find.textContaining('support'), findsNothing);
  });

  testWidgets('each entry type has its own sentence, tag and magnitude', (
    t,
  ) async {
    await pump(
      t,
      FakeStatement(
        first: statement(
          balance: 7600,
          rows: [
            // a collection with no order: it prints its own word and its own
            // amount, which is what this test is about. An order's line prints
            // its code and its three figures instead.
            ledgerRow(
              id: 5,
              kind: RiderLedgerKind.cashCollected,
              amount: 10000,
            ),
            ledgerRow(id: 4, kind: RiderLedgerKind.earning, amount: -2400),
            ledgerRow(id: 3, kind: RiderLedgerKind.handedIn, amount: -5000),
            ledgerRow(id: 2, kind: RiderLedgerKind.paidOut, amount: 2000),
            ledgerRow(id: 1, kind: RiderLedgerKind.other, amount: -700),
          ],
        ),
      ),
    );
    // A ListView builds only what is near the viewport, and five rows plus the
    // header are taller than a phone screen, so the last rows would not exist to
    // be found. This test is about each row's copy, not about where the fold
    // falls; the frames cover the fold.
    t.view.physicalSize = const Size(1170, 5200);
    t.view.devicePixelRatio = 3.0;
    await t.pumpAndSettle();

    // The three column words sit once, in a heading row above the list, instead
    // of in every row. The tag that used to spell the direction out is gone:
    // the row's own word and its amount carry it, and a sentence per row was
    // the talking Ali cut.
    expect(find.text('Collected'), findsOneWidget);
    expect(find.text('Earned'), findsOneWidget);
    expect(find.text('Owes'), findsOneWidget);
    // Each row still says what it was, on the line that also carries its time.
    expect(find.textContaining(RegExp('Collected\\s+5 Dec')), findsOneWidget);
    expect(find.textContaining('Credited'), findsOneWidget);
    expect(find.textContaining('Handed in'), findsOneWidget);
    expect(find.textContaining('Paid out'), findsOneWidget);
    expect(find.textContaining('Other entry'), findsOneWidget);
    // the amounts carry no unit, because the header carries it once and three
    // "EGP"s do not fit a 320 screen. The Owes column prints the line's effect
    // on the balance, so the three rows that take money off it carry a minus
    // and the two that add to it are bare.
    expect(find.text('100'), findsOneWidget);
    expect(find.text('\u221224'), findsOneWidget);
    expect(find.text('\u221250'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('\u22127'), findsOneWidget);
  });

  testWidgets('rows carry the order code and a date line per day', (t) async {
    await pump(
      t,
      FakeStatement(
        first: statement(
          rows: [
            ledgerRow(
              id: 2,
              amount: 1000,
              code: 'MK-1001',
              at: DateTime(2026, 12, 5, 20, 30),
            ),
            ledgerRow(id: 1, amount: 1000, at: DateTime(2026, 12, 4, 18, 5)),
          ],
        ),
      ),
    );
    // the code and the time share one quiet line: the code is the bare
    // identifier, with no "Order" in front of it, because that word cost the
    // width the time needs on a 320 screen at text scale 1.3
    expect(find.textContaining('MK-1001'), findsOneWidget);
    expect(find.text('5 Dec'), findsOneWidget);
    expect(find.text('4 Dec'), findsOneWidget);
  });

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

  testWidgets(
    'an empty ledger keeps the header and says there is nothing yet',
    (t) async {
      await pump(t, FakeStatement(first: statement()));
      expect(find.text('No entries yet'), findsOneWidget);
      expect(find.byKey(const Key('rider_done_balance')), findsOneWidget);
    },
  );

  testWidgets('a failed read is an error and prints no figure at all', (
    t,
  ) async {
    await pump(t, FakeStatement(first: statement(), failFirst: true));
    expect(find.text("Couldn't load. Try again"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(
      find.byKey(const Key('rider_done_balance')),
      findsNothing,
      reason: 'a zero would say square when the truth is unknown',
    );
  });

  testWidgets('see older loads the next page and then goes away', (t) async {
    final repo = FakeStatement(
      first: statement(balance: 9000, rows: ledgerRows(30)),
      more: statement(rows: ledgerRows(2, topId: 70)),
    );
    await pump(t, repo);
    // the button sits under thirty rows, and a ListView builds only what is near
    // the viewport, so it has to be scrolled to before it can be found
    await t.scrollUntilVisible(find.text('See older'), 400);
    expect(find.text('See older'), findsOneWidget);
    await t.tap(find.text('See older'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(repo.calls, [null, 71]);
    expect(find.text('See older'), findsNothing);
  });

  test('no forbidden word reaches this screen', () {
    // Spec 7: cash, holding, in your hand and earned never appear. Two keys are
    // named exceptions rather than dropped strings the spec asks for:
    //   riderDoneRowPayout - a payout is the one thing the ledger says the
    //     company did, and "paid out" is its plain name;
    //   riderDoneColEarned - the money column. Ali asked for the word himself on
    //     8 Dec 2026 ("what he earned"), so §7's ban no longer covers it.
    // A third use of either word anywhere else on the screen still fails here.
    const allowed = {'riderDoneRowPayout', 'riderDoneColEarned'};
    final en = jsonDecode(
      File('lib/l10n/rider_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final ar = jsonDecode(
      File('lib/l10n/rider_ar.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final keys = en.keys.where(
      (k) => k.startsWith('riderDone') && !k.startsWith('@'),
    );
    for (final key in keys) {
      if (allowed.contains(key)) continue;
      final text = (en[key] as String).toLowerCase();
      for (final word in [
        'cash',
        'holding',
        'in your hand',
        'earned',
        'paid',
      ]) {
        expect(text.contains(word), isFalse, reason: '$key says "$word"');
      }
      expect((ar[key] as String).contains('كاش'), isFalse, reason: key);
    }
  });
}
