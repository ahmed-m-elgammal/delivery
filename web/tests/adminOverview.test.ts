import assert from 'node:assert/strict';
import { test } from 'node:test';
import { earlierDayCount } from '../src/features/admin-overview/domain/overview-insight.ts';
import {
  buildOverview,
  commissionOf,
  recentDayKeys,
  summarizeDay,
  type OverviewOrder,
} from '../src/features/admin-overview/domain/overview.ts';

const order = (over: Partial<OverviewOrder>): OverviewOrder => ({
  id: 'o',
  day: '2026-12-04',
  status: 'delivered',
  fulfilment: 'delivery',
  deliveryMode: 'platform_riders',
  itemsPiasters: 20000,
  deliveryFeePiasters: 2500,
  ...over,
});

test('commission: rules-v1 example, 20% of 3750 is 750', () => {
  assert.equal(commissionOf(3750, 20), 750);
});

test('commission rounds half up on whole piasters', () => {
  assert.equal(commissionOf(2, 25), 1);
  assert.equal(commissionOf(2250, 25), 563);
});

test('income is the commission on delivered platform-rider delivery fees only', () => {
  const figures = summarizeDay(
    [
      order({ id: 'a' }),
      order({ id: 'b', fulfilment: 'pickup', deliveryFeePiasters: 0 }),
      order({ id: 'c', deliveryMode: 'own_riders' }),
      order({ id: 'd', status: 'open' }),
    ],
    '2026-12-04',
    20,
  );
  assert.equal(figures.feesPiasters, 2500);
  assert.equal(figures.incomePiasters, 500);
});

test('sales count the food of delivered orders only, never fees', () => {
  const figures = summarizeDay(
    [order({ itemsPiasters: 10000 }), order({ itemsPiasters: 5000, status: 'cancelled' })],
    '2026-12-04',
    25,
  );
  assert.equal(figures.salesPiasters, 10000);
  assert.equal(figures.delivered, 1);
});

test('placed, open and lost counts split by status; other days are ignored', () => {
  const figures = summarizeDay(
    [
      order({ status: 'open' }),
      order({ status: 'cancelled' }),
      order({ status: 'refused' }),
      order({ day: '2026-12-03' }),
    ],
    '2026-12-04',
    25,
  );
  assert.deepEqual([figures.placed, figures.open, figures.lost, figures.delivered], [3, 1, 2, 0]);
});

test('recent days run newest first across a month boundary', () => {
  assert.deepEqual(recentDayKeys('2026-12-02', 4), [
    '2026-12-02',
    '2026-12-01',
    '2026-11-30',
    '2026-11-29',
  ]);
});

test('overview: today is the first recent day and the percent is kept', () => {
  const overview = buildOverview([order({})], '2026-12-04', 25, 7);
  assert.equal(overview.recentDays.length, 7);
  assert.equal(overview.today.day, '2026-12-04');
  assert.equal(overview.commissionPct, 25);
});

test('the delta window counts the earlier days shown, never today', () => {
  assert.equal(earlierDayCount(buildOverview([order({})], '2026-12-04', 25, 7)), 6);
  assert.equal(earlierDayCount(buildOverview([order({})], '2026-12-04', 25, 1)), 0);
});
