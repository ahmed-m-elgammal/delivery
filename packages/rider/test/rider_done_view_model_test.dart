import 'package:flutter_test/flutter_test.dart';
import 'package:rider/rider.dart';
import 'package:rider/src/presentation/rider_done_view_model.dart';

import 'support/fake_statement.dart';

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
    expect(vm.statement, isNull, reason: 'no figures at all, so nothing can print as square');
    vm.dispose();
  });

  test('a failed refresh over data keeps the figures and marks them stale', () async {
    final repo = FakeStatement(first: statement(balance: 15000, rows: ledgerRows(2)));
    final vm = RiderDoneViewModel(statements: repo);
    await vm.load();
    repo.failFirst = true;
    await vm.load();
    expect(vm.status, RiderDoneStatus.ready);
    expect(vm.stale, isTrue);
    expect(vm.statement!.balancePiasters, 15000);
    expect(vm.rows, hasLength(2));
    vm.dispose();
  });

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
    expect(vm.statement!.balancePiasters, 9000, reason: 'a page never changes the header figure');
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

  test('no page is asked for when the last one was short', () async {
    final repo = FakeStatement(first: statement(rows: ledgerRows(2)));
    final vm = RiderDoneViewModel(statements: repo, pageSize: 30);
    await vm.load();
    await vm.loadMore();
    expect(repo.calls, [null]);
    vm.dispose();
  });
}
