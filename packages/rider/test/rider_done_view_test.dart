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
    expect(find.text('مفيش عليك ولا ليك حاجة'), findsOneWidget);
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
    expect(find.text('To settle your account, call support'), findsNothing);
  });

  testWidgets('the settle line appears only when support can be called', (
    t,
  ) async {
    await pump(
      t,
      FakeStatement(first: statement(balance: -25000)),
      onCallSupport: () {},
    );
    expect(find.text('To settle your account, call support'), findsOneWidget);
  });

  testWidgets('a rider with company money is told how to hand it in', (
    t,
  ) async {
    await pump(
      t,
      FakeStatement(first: statement(balance: 20000)),
      onCallSupport: () {},
    );
    expect(
      find.text('To hand in what you collected, call support'),
      findsOneWidget,
    );
    expect(
      find.text('To settle your account, call support'),
      findsNothing,
      reason: 'he owes nothing, so he is not told how to get paid',
    );
  });

  testWidgets('the hand-in line says the same thing in Arabic', (t) async {
    await pump(
      t,
      FakeStatement(first: statement(balance: 20000)),
      locale: const Locale('ar'),
      onCallSupport: () {},
    );
    expect(find.text('عشان تسلّم اللي حصّلته، كلّم الدعم'), findsOneWidget);
  });

  testWidgets('no settle line at all when support cannot be called', (t) async {
    await pump(t, FakeStatement(first: statement(balance: 20000)));
    expect(find.textContaining('call support'), findsNothing);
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
            ledgerRow(
              id: 5,
              kind: RiderLedgerKind.cashCollected,
              amount: 10000,
              code: 'MK-1',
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

    expect(find.text('Collected'), findsOneWidget);
    expect(find.text('Credited'), findsOneWidget);
    expect(find.text('Handed in'), findsOneWidget);
    expect(find.text('Paid out'), findsOneWidget);
    expect(find.text('Other entry'), findsOneWidget);
    expect(find.text('Adds to what you owe'), findsOneWidget);
    expect(find.text('Reduces what you owe'), findsOneWidget);
    // an entry type the app does not know gets no direction and no arrow: the
    // word and the arrow would both be a claim the data does not support
    expect(find.text('A movement on your account'), findsOneWidget);
    // an earning is in his favour whether he owes or is owed, so its tag names
    // no debt: a rider in credit does not owe anything to reduce
    expect(find.text('Counts in your favour'), findsOneWidget);
    expect(find.text('Reduces what the company owes you'), findsOneWidget);
    expect(find.text('100 EGP'), findsOneWidget);
    expect(find.text('24 EGP'), findsOneWidget);
    expect(find.text('50 EGP'), findsOneWidget);
    expect(find.text('20 EGP'), findsOneWidget);
    expect(find.text('7 EGP'), findsOneWidget);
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
    // the code and the time now share one quiet line under the row, so the
    // code is found inside that line rather than as its own Text
    expect(find.textContaining('Order MK-1001'), findsOneWidget);
    expect(find.text('5 Dec'), findsOneWidget);
    expect(find.text('4 Dec'), findsOneWidget);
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

  test('the caption keeps the balance identity whatever its words are', () {
    // Section 2: the caption's terms and signs are the expression `balance`
    // is: collected - handed in - credited + paid out. The layout pass
    // shortened this line to "Collected minus handed in, plus credits and
    // payouts", which adds the credits instead of taking them off; on the
    // frames' own fixture that sentence was 94.00 away from the figure above
    // it. This does not pin the wording, so Ali can reword the sentence: it
    // pins the arithmetic, which is the part a shorter sentence can get wrong.
    final en = jsonDecode(
      File('lib/l10n/rider_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final ar = jsonDecode(
      File('lib/l10n/rider_ar.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final caption = (en['riderDoneNetCaption'] as String).toLowerCase();
    for (final term in ['collect', 'handed in', 'credit', 'paid']) {
      expect(caption.contains(term), isTrue, reason: 'the caption names $term');
    }
    expect(
      'plus'.allMatches(caption).length,
      1,
      reason: 'exactly one term adds to the balance: the payout',
    );
    expect(
      caption.indexOf('plus'),
      greaterThan(caption.indexOf('credit')),
      reason: 'credits are subtracted, so the one plus comes after them',
    );
    expect(
      caption.indexOf('minus'),
      lessThan(caption.indexOf('credit')),
      reason: 'credits sit on the minus side of the sentence',
    );
    // Arabic says the same two words for the signs.
    final arabic = ar['riderDoneNetCaption'] as String;
    expect('زايد'.allMatches(arabic).length, 1, reason: 'one term adds');
    expect(
      arabic.indexOf('زايد'),
      greaterThan(arabic.indexOf('اتحسب')),
      reason: 'the credited term is subtracted, so زايد comes after it',
    );
    expect(
      arabic.indexOf('ناقص'),
      lessThan(arabic.indexOf('اتحسب')),
      reason: 'credits sit on the minus side of the Arabic sentence too',
    );
  });

  test('no forbidden word reaches this screen', () {
    // Spec 7: cash, holding, in your hand and earned never appear. "Paid" is
    // allowed on the payout row, because a payout is the one thing the ledger
    // says the company did. Two keys carry it and the test names both rather
    // than dropping a string the spec asks for: the payout row's label, and the
    // header caption, whose copy in §9 ends "plus what the company paid you".
    // §7 says a second use fails; §9's copy table requires that second use. The
    // copy table wins and the exception is written down here.
    const allowed = {'riderDoneRowPayout', 'riderDoneNetCaption'};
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
