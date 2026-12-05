import assert from 'node:assert/strict';
import test from 'node:test';
import { hourlySeries, stuckByWaiting, stuckOrdersByOrder, worstStuck } from '../src/features/admin-ops/domain/ops-insight.ts';
import type { StuckOrder } from '../src/features/admin-ops/domain/dispatch.ts';

const row = (code: string, over: number, waitingOn: 'vendor' | 'rider' | 'customer'): StuckOrder =>
  ({ partId: code, orderCode: code, stuckOverMin: over, waitingOn }) as unknown as StuckOrder;

test('stuckByWaiting counts each side', () => {
  const rows = [row('A', 5, 'vendor'), row('B', 9, 'rider'), row('C', 2, 'vendor')];
  assert.deepEqual(stuckByWaiting(rows), { vendor: 2, rider: 1, customer: 0 });
});

test('worstStuck picks the most overdue order', () => {
  assert.equal(worstStuck([row('A', 5, 'vendor'), row('B', 9, 'rider')])?.orderCode, 'B');
  assert.equal(worstStuck([]), null);
});

test('the hourly series fills the quiet hours with zeros', () => {
  const rows = [
    { dow: 0, hour: 13, parts: 4, unassigned: 1, assignMedMin: 6 },
    { dow: 0, hour: 21, parts: 26, unassigned: 2, assignMedMin: 9 },
  ];
  const series = hourlySeries(rows);
  assert.equal(series.length, 24);
  assert.deepEqual(series.map((row) => row.hour), [...Array(24).keys()]);
  assert.equal(series[13].parts, 4);
  assert.equal(series[21].parts, 26);
  assert.equal(series[17].parts, 0);
  assert.equal(series[17].unassigned, 0);
});

test('one stuck order counts once even when two of its parts are late', () => {
  const rows = [row('A', 40.2, 'vendor'), row('A', 12.4, 'rider'), row('B', 5, 'vendor')];
  const byOrder = stuckOrdersByOrder(rows);
  assert.equal(byOrder.length, 2);
  assert.equal(byOrder.find((r) => r.orderCode === 'A')?.stuckOverMin, 40.2);
  // the tiles count orders too, and each order is counted on its worst side
  assert.deepEqual(stuckByWaiting(byOrder), { vendor: 2, rider: 0, customer: 0 });
  assert.equal(stuckOrdersByOrder([]).length, 0);
});
