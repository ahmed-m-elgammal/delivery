import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rider/src/domain/rider_statement.dart';
import 'package:rider/src/presentation/rider_done_view_model.dart';

import 'support/fake_statement.dart';

/// Answers the opening read at once and holds every page until the test lets it
/// go, so a refresh can land while a page is still in flight.
class _HeldPage implements RiderStatementRepository {
  _HeldPage(this.first);

  final RiderStatement first;
  final pages = <Completer<RiderStatement>>[];

  @override
  Future<RiderStatement> load({int limit = 20, int? before}) {
    if (before == null) return Future.value(first);
    final page = Completer<RiderStatement>();
    pages.add(page);
    return page.future;
  }
}

void main() {
  test('the opening call is one page with no cursor', () async {
    final repo = FakeStatement(first: statement(rows: ledgerRows(3)));
    final vm = RiderDoneViewModel(statements: repo, pageSize: 30);
    await vm.load();
    expect(repo.calls, [null]);
    expect(vm.status, RiderDoneStatus.ready);
    expect(vm.rows, hasLength(3));
    expect(vm.stale, isFalse);
    vm.dispose();
  });

  test('a full page leaves more, a short page is the end', () async {
    final full = FakeStatement(first: statement(rows: ledgerRows(30)));
    final vm = RiderDoneViewModel(statements: full, pageSize: 30);
    await vm.load();
    expect(vm.hasMore, isTrue);
    vm.dispose();

    final short = FakeStatement(first: statement(rows: ledgerRows(29)));
    final vm2 = RiderDoneViewModel(statements: short, pageSize: 30);
    await vm2.load();
    expect(vm2.hasMore, isFalse);
    vm2.dispose();
  });

  test('a failed first read is an error, not a zero balance', () async {
    final repo = FakeStatement(first: statement(), failFirst: true);
    final vm = RiderDoneViewModel(statements: repo);
    await vm.load();
    expect(vm.status, RiderDoneStatus.error);
    expect(
      vm.statement,
      isNull,
      reason: 'no figures at all, so nothing can print as square',
    );
    vm.dispose();
  });

  test(
    'a failed refresh over data keeps the figures and marks them stale',
    () async {
      final repo = FakeStatement(
        first: statement(balance: 15000, rows: ledgerRows(2)),
      );
      final vm = RiderDoneViewModel(statements: repo);
      await vm.load();
      repo.failFirst = true;
      await vm.load();
      expect(vm.status, RiderDoneStatus.ready);
      expect(vm.stale, isTrue);
      expect(vm.statement!.balancePiasters, 15000);
      expect(vm.rows, hasLength(2));
      vm.dispose();
    },
  );

  test('see older asks with the last id and appends', () async {
    final repo = FakeStatement(
      first: statement(balance: 9000, rows: ledgerRows(30, topId: 100)),
      more: statement(rows: ledgerRows(5, topId: 70)),
    );
    final vm = RiderDoneViewModel(statements: repo, pageSize: 30);
    await vm.load();
    await vm.loadMore();
    expect(repo.calls, [null, 71]);
    expect(vm.rows, hasLength(35));
    expect(vm.hasMore, isFalse);
    expect(
      vm.statement!.balancePiasters,
      9000,
      reason: 'a page never changes the header figure',
    );
    vm.dispose();
  });

  test('a failed page keeps the rows and offers the button again', () async {
    final repo = FakeStatement(
      first: statement(rows: ledgerRows(30)),
      more: statement(rows: ledgerRows(1, topId: 60)),
    );
    final vm = RiderDoneViewModel(statements: repo, pageSize: 30);
    await vm.load();
    repo.more = null;
    await vm.loadMore();
    expect(vm.moreFailed, isTrue);
    expect(vm.rows, hasLength(30));
    expect(vm.hasMore, isTrue);
    vm.dispose();
  });

  test('a page a refresh voided leaves nothing spinning', () async {
    // The reviewer's case: "see older" is in flight when a refresh lands. The
    // refresh replaces the list, so the late page has nothing to append to. If
    // its loadingMore flag were left set, the button would spin for good on a
    // list that is complete and current.
    final repo = _HeldPage(statement(rows: ledgerRows(30)));
    final vm = RiderDoneViewModel(statements: repo, pageSize: 30);
    await vm.load();
    expect(vm.hasMore, isTrue);

    final more = vm.loadMore();
    expect(vm.loadingMore, isTrue);
    expect(repo.pages, hasLength(1));

    await vm.load();
    expect(vm.loadingMore, isFalse, reason: 'the refresh replaced the list');
    expect(vm.rows, hasLength(30));

    repo.pages.single.complete(statement(rows: ledgerRows(30, topId: 70)));
    await more;
    expect(vm.loadingMore, isFalse, reason: 'the late page changed nothing');
    expect(vm.rows, hasLength(30));
    expect(
      vm.rows.first.id,
      100,
      reason: 'the refreshed page, not the late one',
    );
    vm.dispose();
  });

  test('no page is asked for when the last one was short', () async {
    final repo = FakeStatement(first: statement(rows: ledgerRows(2)));
    final vm = RiderDoneViewModel(statements: repo, pageSize: 30);
    await vm.load();
    await vm.loadMore();
    expect(repo.calls, [null]);
    vm.dispose();
  });

  test(
    'tab reads expire at sixty seconds; forced reads never use cache',
    () async {
      var now = DateTime(2026, 12, 6, 10);
      final repo = FakeStatement(first: statement());
      final vm = RiderDoneViewModel(statements: repo, clock: () => now);
      await vm.load();
      now = now.add(const Duration(seconds: 59));
      await vm.loadIfStale();
      expect(repo.calls.length, 1);
      now = now.add(const Duration(seconds: 1));
      await vm.loadIfStale();
      expect(repo.calls.length, 2);
      await vm.load();
      expect(repo.calls.length, 3);
      vm.dispose();
    },
  );
}
