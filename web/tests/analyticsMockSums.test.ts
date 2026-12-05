import assert from 'node:assert/strict';
import { test } from 'node:test';
import { adminAnalyticsRepository } from '../src/features/admin-analytics/data/mock-analytics-repository.ts';
import { riderPayUnallocated } from '../src/features/admin-analytics/presentation/plain-analytics.ts';
import type { KpiPeriod } from '../src/features/admin-analytics/domain/analytics.ts';

const PERIODS: KpiPeriod[] = ['today', '7d', '30d'];

// The demo build is the only place Ali sees the whole money screen at once, so
// it has to add up: the money card's rider pay and fees are the rider rows it
// shows, and the day chart is the same platform fee split by day.
test('the demo money card adds up to the rider rows on the same screen', async () => {
  for (const period of PERIODS) {
    const revenue = await adminAnalyticsRepository.revenue(period);
    const economics = await adminAnalyticsRepository.riderEconomics(period);
    const earnings = economics.riders.reduce((sum, row) => sum + row.earningsPiasters, 0);
    assert.equal(revenue.riderEarningsPiasters, earnings, `rider pay at ${period}`);
    assert.equal(
      revenue.deliveryFeesPiasters,
      revenue.commissionPiasters + revenue.riderEarningsPiasters,
      `fees are your fee plus rider pay at ${period}`,
    );
    const byDay = revenue.byDay.reduce((sum, day) => sum + day.commissionPiasters, 0);
    assert.equal(byDay, revenue.commissionPiasters, `the day chart sums to your fee at ${period}`);
    assert.equal(riderPayUnallocated(revenue, economics), 0, `nothing unallocated at ${period}`);
  }
});

test('rider pay that belongs to no rider row is reported as the remainder', () => {
  const revenue = { riderEarningsPiasters: 100_000 } as never;
  const economics = { riders: [{ earningsPiasters: 60_000 }, { earningsPiasters: 25_000 }] } as never;
  assert.equal(riderPayUnallocated(revenue, economics), 15_000);
});
