import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view.dart';
import 'package:rider/src/presentation/rider_done_view_model.dart';
import 'package:rider/src/presentation/rider_history_view.dart';
import 'package:rider/src/presentation/rider_ledger_tile.dart';
import 'package:rider/src/presentation/rider_online_pill.dart';
import 'package:rider/src/presentation/rider_presence_view_model.dart';

import 'support/account_harness.dart';
import 'support/fake_account.dart';
import 'support/fake_shift.dart';
import 'support/rider_e2e_payloads.dart';

/// The three tabs against the server's own answers.
///
/// The payloads in support/rider_e2e_payloads.dart are what
/// rider_statement(...) and rider_order_history(...) returned on PostgreSQL 16
/// over the fixture in supabase/tests/0150_tester_money_history_presence.sql:
/// one split order, 2 x 8000 (vendor A) + 1 x 6000 (vendor B), fee 3125,
/// commission 20 percent, so collected 25125, earned 2500 and the order net
/// 22625. Nothing here invents a figure, and nothing here derives one from
/// another: every number asserted below is a string the database sent.
void main() {
  RiderStatement statement(String json) => RiderStatement.fromJson(
    (jsonDecode(json) as Map).cast<String, dynamic>(),
  );

  RiderHistoryPage history(String json) => RiderHistoryPage.fromJson(
    (jsonDecode(json) as Map).cast<String, dynamic>(),
  );

  /// The cell the tile prints under a column heading, found by its key prefix
  /// because the row id belongs to the payload and not to this test.
  Finder cell(String prefix) => find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(prefix),
  );

  String textOf(WidgetTester t, Finder f) => t.widget<Text>(f).data!;

  /// The time both tabs print for an instant, in the app's own words.
  String stamp(RiderLocalizations l10n, DateTime at) => l10n.riderDoneWhen(
    AppDateFormat.dayMonth(at, 'en'),
    AppDateFormat.time(at, 'en').replaceAll(' ', '\u00A0'),
  );

  testWidgets('the money tab prints the server figures for a split order', (
    t,
  ) async {
    final page = statement(statementPageOne);
    await pumpRider(t, Scaffold(body: RiderDoneView(statements: _Pages(page))));
    expect(
      textOf(t, find.byKey(const Key('rider_done_balance'))),
      '226.25',
      reason: 'the header is the balance the function returned',
    );
    expect(
      find.byType(RiderLedgerTile),
      findsOneWidget,
      reason: 'two ledger rows of one order are one line on the screen',
    );
    expect(textOf(t, cell('rider_ledger_collected_')), '251.25');
    expect(textOf(t, cell('rider_ledger_earned_')), '25');
    expect(textOf(t, cell('rider_ledger_amount_')), '226.25');
  });

  testWidgets('a page holding one row of the order still prints the order', (
    t,
  ) async {
    // This page carries one of the order's rows and its own amount is 25. The
    // three figures printed must be the order's, because the server summed the
    // order and not the page.
    final page = statement(statementOneBag);
    expect(page.rows, hasLength(1));
    await pumpRider(t, Scaffold(body: RiderDoneView(statements: _Pages(page))));
    expect(textOf(t, find.byKey(const Key('rider_done_balance'))), '166.25');
    expect(textOf(t, cell('rider_ledger_collected_')), '191.25');
    expect(textOf(t, cell('rider_ledger_earned_')), '25');
    expect(textOf(t, cell('rider_ledger_amount_')), '166.25');
    expect(
      textOf(t, cell('rider_ledger_amount_')),
      isNot('25'),
      reason: 'the row amount is not the order net',
    );
  });

  test(
    'across a page boundary the order stays one line, same figures',
    () async {
      final repo = _Pages(
        statement(statementPageOne),
        next: statement(statementPageTwo),
      );
      final vm = RiderDoneViewModel(statements: repo, pageSize: 2);
      await vm.load();
      expect(
        vm.rows,
        hasLength(2),
        reason: 'page one holds two of the three rows',
      );
      expect(vm.hasMore, isTrue);
      await vm.loadMore();
      expect(vm.rows, hasLength(3), reason: 'page two adds the third row');
      expect(
        vm.entries,
        hasLength(1),
        reason: 'one line per order, across the cut',
      );
      expect(vm.entries.single.collectedPiasters, 25125);
      expect(vm.entries.single.earnedPiasters, 2500);
      expect(vm.entries.single.netPiasters, 22625);
      expect(
        vm.entries.single.id,
        vm.rows.first.id,
        reason: 'the line is the newest row of the order',
      );
    },
  );

  testWidgets('the balance is the sum of the lines the screen draws', (
    t,
  ) async {
    final page = statement(statementSettled);
    final vm = RiderDoneViewModel(statements: _Pages(page));
    await vm.load();
    expect(
      vm.entries,
      hasLength(4),
      reason: 'one order line, then a hand-in, a credit and a payout',
    );
    final lines = vm.entries.fold<int>(
      0,
      (sum, row) => sum + (row.netPiasters ?? row.amountPiasters),
    );
    expect(
      lines,
      page.balancePiasters,
      reason: 'every order net plus every row that is not an order',
    );
    await pumpRider(t, Scaffold(body: RiderDoneView(statements: _Pages(page))));
    expect(textOf(t, find.byKey(const Key('rider_done_balance'))), '0');
    final amounts = t
        .widgetList<Text>(cell('rider_ledger_amount_'))
        .map((w) => w.data)
        .toList();
    expect(amounts, hasLength(4));
    expect(
      amounts,
      containsAll(<String>['226.25', '\u2212226.25', '\u221225', '25']),
      reason: 'the hand-in and the credit print with a minus, the payout bare',
    );
  });

  testWidgets('history has no line while a bag is still with him', (t) async {
    final live = history(historyWhileLive);
    expect(live.rows, isEmpty);
    await pumpRider(
      t,
      Scaffold(body: RiderHistoryView(history: _HistoryPages(live))),
    );
    expect(find.byType(RiderLedgerTile), findsNothing);
    expect(
      find.text(statement(statementPageOne).rows.first.orderCode!),
      findsNothing,
      reason: 'the order the money tab already has is not history yet',
    );
  });

  testWidgets('history shows one line per order once every part is terminal', (
    t,
  ) async {
    final done = history(historyWhenDone);
    expect(done.rows, hasLength(1), reason: 'one line per order, not per part');
    final entry = done.rows.single;
    final order = statement(statementPageOne).rows.first;
    expect(entry.orderCode, order.orderCode);
    expect(entry.status, 'delivered');
    await pumpRider(
      t,
      Scaffold(body: RiderHistoryView(history: _HistoryPages(done))),
    );
    expect(find.text(entry.orderCode!), findsOneWidget);
    expect(
      find.text(l10nOf(t, RiderHistoryView).riderStatusDelivered),
      findsOneWidget,
    );
  });

  testWidgets('one order, one time, on both tabs', (t) async {
    final order = statement(statementPageOne).rows.first;
    final entry = history(historyWhenDone).rows.single;
    expect(
      entry.at,
      order.orderEndedAt,
      reason: 'history at is the money line ended_at, to the instant',
    );
    expect(
      entry.at,
      isNot(order.createdAt),
      reason: 'and not the moment the ledger row was written',
    );
    await pumpRider(
      t,
      Scaffold(
        body: RiderDoneView(statements: _Pages(statement(statementPageOne))),
      ),
    );
    final money = stamp(l10nOf(t, RiderDoneView), entry.at!);
    expect(
      find.textContaining(money),
      findsOneWidget,
      reason: 'the money line prints that time',
    );
    await pumpRider(
      t,
      Scaffold(
        body: RiderHistoryView(
          history: _HistoryPages(history(historyWhenDone)),
        ),
      ),
    );
    final past = stamp(l10nOf(t, RiderHistoryView), entry.at!);
    expect(past, money, reason: 'the two tabs format it the same way');
    expect(find.text(past), findsOneWidget);
  });

  testWidgets('going offline with an active part says so instead of going', (
    t,
  ) async {
    final account = FakeAccount(online: true)
      ..nextWrite = const RiderRefusal(RiderRefusalCode.activePart);
    final vm = RiderPresenceViewModel(
      shifts: FakeShifts(shift: FakeShifts.open(online: true)),
      account: account,
      hasUnfinished: () => true,
    );
    await vm.load();
    await pumpRider(
      t,
      Scaffold(body: RiderOnlineHeader(viewModel: vm, canCallSupport: false)),
    );
    final l10n = l10nOf(t, RiderOnlineHeader);
    await t.tap(find.text(l10n.riderGoOffline));
    await t.pumpAndSettle();
    expect(vm.online, isTrue, reason: 'a refused write changes nothing');
    expect(account.onlineWrites, <bool>[false], reason: 'the server was asked');
    expect(find.text(l10n.riderOnline), findsWidgets);
    expect(
      find.text(l10n.riderRefusedActivePart),
      findsOneWidget,
      reason: 'the refusal is on the screen, not silent',
    );
    expect(find.text(l10n.riderOk), findsOneWidget);
  });
  testWidgets('a live order prints its code and no time', (t) async {
    final page = statement(statementOneBag);
    final row = page.rows.single;
    expect(row.orderEndedAt, isNull, reason: 'the server sends no end yet');
    expect(row.orderId, isNotNull, reason: 'order_id is a uuid, so it parses');
    await pumpRider(t, Scaffold(body: RiderDoneView(statements: _Pages(page))));
    expect(
      t.widget<Text>(find.byKey(const Key('rider_done_balance'))).data,
      '166.25',
      reason: 'the figures are still the order\'s',
    );
    expect(
      find.text(row.orderCode!),
      findsOneWidget,
      reason: 'the line is named by its code alone',
    );
    final clock = AppDateFormat.time(
      row.createdAt!,
      'en',
    ).replaceAll(' ', '\u00A0');
    expect(
      find.textContaining(clock),
      findsNothing,
      reason: 'no time on a line for an order that has not ended',
    );
  });
}

class _Pages implements RiderStatementRepository {
  _Pages(this.first, {this.next});

  final RiderStatement first;
  final RiderStatement? next;
  int reads = 0;

  @override
  Future<RiderStatement> load({int limit = 20, int? before}) async {
    reads++;
    return before == null ? first : (next ?? first);
  }
}

class _HistoryPages implements RiderHistoryRepository {
  _HistoryPages(this.page);

  final RiderHistoryPage page;

  @override
  Future<RiderHistoryPage> load({int limit = 20, int? before}) async => page;
}
