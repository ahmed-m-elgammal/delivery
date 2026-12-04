import assert from 'node:assert/strict';
import { test } from 'node:test';
import { buildOverview, type OverviewOrder } from '../src/features/admin-overview/domain/overview.ts';
import { changeVsEarlier, chronological, leadKind, riderShare } from '../src/features/admin-overview/domain/overview-insight.ts';
import { largest, owing } from '../src/features/admin-settlements/domain/settlements-insight.ts';
import type { SettlementAccount } from '../src/features/admin-settlements/domain/settlements.ts';

const order = (id: string, day: string, status: OverviewOrder['status'], items: number, fee: number): OverviewOrder => ({
  id, day, status, fulfilment: 'delivery', deliveryMode: 'platform_riders', itemsPiasters: items, deliveryFeePiasters: fee,
});

const overview = buildOverview(
  [
    order('a', '2026-12-04', 'delivered', 20000, 2500),
    order('b', '2026-12-03', 'delivered', 10000, 2500),
    order('c', '2026-12-02', 'delivered', 30000, 2500),
  ],
  '2026-12-04',
  25,
  3,
);

test('riders keep the delivery fee minus the commission', () => {
  assert.equal(overview.today.incomePiasters, 625);
  assert.equal(riderShare(overview.today), 1875);
});

test('chronological reads oldest first', () => {
  assert.deepEqual(chronological(overview).map((d) => d.day), ['2026-12-02', '2026-12-03', '2026-12-04']);
});

test('change is against the daily average of the earlier days', () => {
  // earlier sales 10000 and 30000 average 20000; today 20000
  assert.equal(changeVsEarlier(overview, (d) => d.salesPiasters), 0);
  assert.equal(changeVsEarlier(overview, (d) => d.placed), 0);
  const one = buildOverview([order('a', '2026-12-04', 'delivered', 100, 0)], '2026-12-04', 25, 1);
  assert.equal(changeVsEarlier(one, (d) => d.placed), null);
  const zeros = buildOverview([order('a', '2026-12-04', 'delivered', 100, 0)], '2026-12-04', 25, 3);
  assert.equal(changeVsEarlier(zeros, (d) => d.salesPiasters), null);
});

test('lead is the nothing-delivered sentence until one order is delivered', () => {
  assert.equal(leadKind(overview.today), 'someDelivered');
  assert.equal(leadKind(buildOverview([order('a', '2026-12-04', 'open', 100, 0)], '2026-12-04', 25, 1).today), 'none');
});

const account = (id: string, en: string, balance: number): SettlementAccount => ({
  accountId: id, nameAr: en, nameEn: en, balancePiasters: balance, lastSettledAt: null,
});

test('owing lists only positive balances, largest first, ties by name', () => {
  const list = [account('1', 'Zed', 500), account('2', 'Amr', 500), account('3', 'Kim', 0), account('4', 'Neg', -100), account('5', 'Big', 900)];
  assert.deepEqual(owing(list).map((a) => a.accountId), ['5', '2', '1']);
  assert.equal(largest(list)?.accountId, '5');
  assert.equal(largest([account('3', 'Kim', 0)]), null);
});

test('the demo settlement lowers the balance and refuses more than it', async () => {
  const { demoSettlementsRepository: repo } = await import('../src/features/admin-settlements/data/demo-settlements-repository.ts');
  const [first] = await repo.accounts('rider');
  assert.ok(first);
  await repo.settle('rider', first.accountId, 1000, 'test');
  const [after] = await repo.accounts('rider');
  assert.equal(after?.balancePiasters, first.balancePiasters - 1000);
  await assert.rejects(repo.settle('rider', first.accountId, first.balancePiasters, ''));
  const statement = await repo.statement('rider', first.accountId, 20, null);
  assert.equal(statement.rows[0]?.amountPiasters, -1000);
});
