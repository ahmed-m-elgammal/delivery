import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseOverview } from '../src/features/admin-overview/data/supabase-overview-repository.ts';

const day = (d: string, n: number) => ({ day: d, placed: n, open: 0, delivered: n, lost: 0, sales: n * 100, fees: n * 10, income: n });

test('the server rows become the overview, today picked by the Cairo date', () => {
  const overview = parseOverview({
    commission_pct: 25,
    today: '2026-12-04',
    days: [day('2026-12-04', 3), day('2026-12-03', 2)],
  });
  assert.equal(overview.today.day, '2026-12-04');
  assert.equal(overview.today.salesPiasters, 300);
  assert.equal(overview.recentDays.length, 2);
  assert.equal(overview.commissionPct, 25);
});

test('an empty answer is an error, not an empty screen', () => {
  assert.throws(() => parseOverview({ commission_pct: 25, today: '2026-12-04', days: [] }));
});
