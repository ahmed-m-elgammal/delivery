import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  EMPTY_FILTER,
  filterRows,
  isFiltering,
  mergeDays,
  windowDays,
} from '../src/features/orders/domain/history-filter.ts';
import type { DayTotals, HistoryRow, OrderDay } from '../src/features/orders/domain/history.ts';

const row = (partId: string, number: string, state: HistoryRow['state'], fulfilment: HistoryRow['fulfilment'], customerName: string | null, placedAt = '2026-12-04T09:00:00Z') =>
  ({ partId, number, state, fulfilment, customerName, placedAt }) as HistoryRow;

const rows = [
  row('1', 'MK-1A2B3C', 'done', 'pickup', 'Mona Adel'),
  row('2', 'MK-4D5E6F', 'lost', 'delivery', 'Omar Said'),
  row('3', 'MK-7A8B9C', 'new', 'delivery', null),
];

test('no filter keeps every row', () => {
  assert.equal(isFiltering(EMPTY_FILTER), false);
  assert.equal(filterRows(rows, EMPTY_FILTER).length, 3);
});

test('query matches number or customer, any case, with or without #', () => {
  assert.deepEqual(filterRows(rows, { ...EMPTY_FILTER, query: '#mk-1a' }).map((r) => r.partId), ['1']);
  assert.deepEqual(filterRows(rows, { ...EMPTY_FILTER, query: ' OMAR ' }).map((r) => r.partId), ['2']);
  assert.equal(filterRows(rows, { ...EMPTY_FILTER, query: 'zzz' }).length, 0);
});

test('status open means neither done nor lost', () => {
  assert.deepEqual(filterRows(rows, { ...EMPTY_FILTER, status: 'open' }).map((r) => r.partId), ['3']);
  assert.deepEqual(filterRows(rows, { ...EMPTY_FILTER, status: 'done' }).map((r) => r.partId), ['1']);
  assert.deepEqual(filterRows(rows, { ...EMPTY_FILTER, status: 'lost' }).map((r) => r.partId), ['2']);
});

test('kind and query combine', () => {
  const f = { status: 'all', kind: 'delivery', query: 'mk-7' } as const;
  assert.deepEqual(filterRows(rows, f).map((r) => r.partId), ['3']);
  assert.equal(isFiltering(f), true);
});

test('a week is seven days ending on the chosen day, oldest first', () => {
  assert.deepEqual(windowDays('2026-12-04', 'day'), ['2026-12-04']);
  const week = windowDays('2026-12-04', 'week');
  assert.equal(week.length, 7);
  assert.equal(week[0], '2026-11-28');
  assert.equal(week[6], '2026-12-04');
});

test('merging days sums totals and lists newest first', () => {
  const totals = (n: number): DayTotals => ({ orders: n, soldPiasters: n * 100, openPiasters: 0, collectedPiasters: 0, pickupPiasters: n, ownRiderPiasters: 0, platformPiasters: 0, lostPiasters: 5, cancelled: 1, rejected: 0 });
  const a: OrderDay = { day: '2026-12-03', rows: [row('a', 'MK-A', 'done', 'pickup', null, '2026-12-03T10:00:00Z')], totals: totals(1), serverTime: 's1' };
  const b: OrderDay = { day: '2026-12-04', rows: [row('b', 'MK-B', 'done', 'pickup', null, '2026-12-04T10:00:00Z')], totals: totals(2), serverTime: 's2' };
  const merged = mergeDays([a, b], '2026-12-04');
  assert.deepEqual(merged.rows.map((r) => r.partId), ['b', 'a']);
  assert.equal(merged.totals.orders, 3);
  assert.equal(merged.totals.soldPiasters, 300);
  assert.equal(merged.totals.lostPiasters, 10);
  assert.equal(merged.day, '2026-12-04');
});
