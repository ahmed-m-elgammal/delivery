import assert from 'node:assert/strict';
import test from 'node:test';
import { stuckByWaiting, worstStuck } from '../src/features/admin-ops/domain/ops-insight.ts';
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
