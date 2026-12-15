import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';
import 'package:rider/src/presentation/rider_done_view_model.dart';
import 'package:test_harness/test_harness.dart';

import 'support/account_harness.dart';
import 'support/fake_statement.dart';

/// "What did I make today", and over the window the ledger on screen covers.
///
/// Both figures are the ledger's own per-order `earned` (0147) added over the
/// entries the app has loaded. The tests pin the three things that decide
/// whether the number is true: which day an entry belongs to (midnight on the
/// phone's calendar), that an order counts once even though it writes two rows,
/// and that a day too long for the pages loaded is reported as a floor rather
/// than passed off as the whole day.
void main() {
  setUpAll(loadBrandFonts);

  // A fixed clock: the figures must not depend on the day the test runs.
  final now = DateTime(2026, 12, 15, 12);

  RiderDoneViewModel viewModel(
    RiderStatementRepository repo, {
    DateTime? clock,
  }) => RiderDoneViewModel(
    statements: repo,
    pageSize: 30,
    clock: () => clock ?? now,
  );

  RiderLedgerRow order({
    required int id,
    required int earned,
    required DateTime endedAt,
    String? orderId,
  }) => ledgerRow(
    id: id,
    kind: RiderLedgerKind.earning,
    amount: -earned,
    code: 'MK-${4000 + id}',
    orderId: orderId ?? '00000000-0000-4000-8000-00000000$id',
    collected: 5000,
    earned: earned,
    net: 5000 - earned,
    at: endedAt.add(const Duration(minutes: 1)),
    endedAt: endedAt,
  );

  test('today is the orders that ended today, each counted once', () async {
    final repo = FakeStatement(
      first: statement(
        balance: 5000,
        rows: [
          // one order, its earning row and its cash row: both carry the
          // order's earned, and adding both would double it
          order(
            id: 4,
            earned: 1250,
            orderId: 'one-order',
            endedAt: DateTime(2026, 12, 15, 18, 40),
          ),
          order(
            id: 3,
            earned: 1250,
            orderId: 'one-order',
            endedAt: DateTime(2026, 12, 15, 18, 40),
          ),
          // yesterday, one minute before midnight: not today
          order(id: 2, earned: 1000, endedAt: DateTime(2026, 12, 14, 23, 59)),
          // a hand-in today: no order, no earning
          ledgerRow(
            id: 1,
            kind: RiderLedgerKind.handedIn,
            amount: -5000,
            at: DateTime(2026, 12, 15, 9),
          ),
        ],
      ),
    );
    final vm = viewModel(repo);
    await vm.load();
    expect(vm.todayEarnedPiasters, 1250);
    expect(vm.periodEarnedPiasters, 2250);
    expect(vm.periodStart, DateTime(2026, 12, 14, 23, 59));
    expect(vm.todayComplete, isTrue);
  });

  test('the boundary of today is midnight on the phone calendar', () async {
    final repo = FakeStatement(
      first: statement(
        balance: 3000,
        rows: [
          order(id: 3, earned: 700, endedAt: DateTime(2026, 12, 15, 0, 1)),
          order(id: 2, earned: 900, endedAt: DateTime(2026, 12, 15, 0, 0)),
          order(id: 1, earned: 1100, endedAt: DateTime(2026, 12, 14, 23, 59)),
        ],
      ),
    );
    final vm = viewModel(repo);
    await vm.load();
    // midnight itself is today; a minute earlier is not
    expect(vm.todayEarnedPiasters, 1600);
    expect(vm.periodEarnedPiasters, 2700);
  });

  test('a day longer than the pages loaded is a floor, not a total', () async {
    // A full page of today's orders and another behind it, for ever: the
    // reader stops at its cap and says so instead of printing a partial day as
    // the day.
    final today = [
      for (var i = 0; i < 30; i++)
        order(id: 100 - i, earned: 100, endedAt: DateTime(2026, 12, 15, 10)),
    ];
    final repo = FakeStatement(
      first: statement(balance: 3000, rows: today),
      more: statement(balance: 3000, rows: today),
    );
    final vm = viewModel(repo);
    await vm.load();
    // load returns after the first paint; the pages behind it are still coming
    await vm.paging;
    expect(vm.todayComplete, isFalse);
    // 180 rows read, deduped to the 30 distinct orders in the fixture
    expect(vm.todayEarnedPiasters, 3000);
    expect(repo.calls.length, 7, reason: 'one opening call and six pages');
  });

  test(
    'a page that fails on the way back to midnight keeps the figure',
    () async {
      final today = [
        for (var i = 0; i < 30; i++)
          order(id: 100 - i, earned: 100, endedAt: DateTime(2026, 12, 15, 10)),
      ];
      // more is null, so every cursor call throws
      final repo = FakeStatement(first: statement(balance: 3000, rows: today));
      final vm = viewModel(repo);
      await vm.load();
      await vm.paging;
      expect(vm.status, RiderDoneStatus.ready);
      expect(vm.todayEarnedPiasters, 3000);
      expect(vm.todayComplete, isFalse);
    },
  );

  test('the first page paints before the pages behind it are read', () async {
    // A busy day: thirty rows all from today, so the reader has to page back.
    // The screen must show the figure the first page supports, and say it is a
    // floor, while the pages behind it are still in flight.
    final today = [
      for (var i = 0; i < 30; i++)
        order(id: 100 - i, earned: 100, endedAt: DateTime(2026, 12, 15, 10)),
    ];
    final gate = Completer<void>();
    final repo = _GatedStatement(
      first: statement(balance: 3000, rows: today),
      gate: gate,
    );
    final vm = viewModel(repo);
    final loading = vm.load();
    await Future<void>.delayed(Duration.zero);
    expect(vm.status, RiderDoneStatus.ready);
    expect(vm.todayEarnedPiasters, 3000);
    expect(vm.todayComplete, isFalse, reason: 'the floor is on screen first');
    expect(repo.cursorCalls, 1, reason: 'and the second page is still coming');
    gate.complete();
    await loading;
    await vm.paging;
    expect(vm.todayComplete, isFalse);
  });

  test('a load that lost its generation stamps nothing', () async {
    final gate = Completer<void>();
    final repo = _GatedStatement(
      first: statement(balance: 100),
      then: statement(balance: 900),
      gate: gate,
    );
    final vm = viewModel(repo);
    final losing = vm.load();
    final winning = vm.load();
    await winning;
    expect(vm.statement!.balancePiasters, 900);
    gate.complete();
    await losing;
    expect(
      vm.statement!.balancePiasters,
      900,
      reason: 'the late page does not overwrite the load that replaced it',
    );
  });

  testWidgets('the header prints both figures, today first', (t) async {
    final repo = FakeStatement(
      first: statement(
        balance: 5000,
        rows: [
          order(id: 2, earned: 1250, endedAt: DateTime(2026, 12, 15, 18, 40)),
          order(id: 1, earned: 1000, endedAt: DateTime(2026, 12, 14, 17, 15)),
        ],
      ),
    );
    await pumpRider(
      t,
      Scaffold(
        body: RiderDoneView(statements: repo, clock: () => now),
      ),
    );
    expect(find.text('Today'), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('rider_money_today'))).data,
      '12.50 EGP',
    );
    expect(find.text('Since 14 Dec'), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('rider_money_period'))).data,
      '22.50 EGP',
    );
  });

  testWidgets('Arabic prints the same two figures with Western digits', (
    t,
  ) async {
    final repo = FakeStatement(
      first: statement(
        balance: 5000,
        rows: [
          order(id: 2, earned: 1250, endedAt: DateTime(2026, 12, 15, 18, 40)),
        ],
      ),
    );
    await pumpRider(
      t,
      Scaffold(
        body: RiderDoneView(statements: repo, clock: () => now),
      ),
      locale: const Locale('ar'),
    );
    expect(find.text('النهارده'), findsOneWidget);
    expect(find.text('من 15 ديسمبر'), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('rider_money_today'))).data,
      '12.50 جنيه',
    );
  });

  testWidgets('a statement with no entries prints no earnings row', (t) async {
    await pumpRider(
      t,
      Scaffold(
        body: RiderDoneView(
          statements: FakeStatement(first: statement()),
          clock: () => now,
        ),
      ),
    );
    expect(find.byKey(const Key('rider_money_today')), findsNothing);
    expect(find.byKey(const Key('rider_money_period')), findsNothing);
  });
}

/// A statement whose cursor pages wait on a gate, so a test can look at the
/// screen between the first page and the pages behind it, and a second opening
/// call that answers [then].
class _GatedStatement implements RiderStatementRepository {
  _GatedStatement({required this.first, this.then, required this.gate});

  final RiderStatement first;
  final RiderStatement? then;
  final Completer<void> gate;
  int opens = 0;
  int cursorCalls = 0;

  @override
  Future<RiderStatement> load({int limit = 20, int? before}) async {
    if (before == null) {
      opens++;
      if (opens == 1) return first;
      return then ?? first;
    }
    cursorCalls++;
    await gate.future;
    return first;
  }
}
