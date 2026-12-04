import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { AdminOverview, DayFigures } from '../src/features/admin-overview/domain/overview.ts';
import {
  overviewBestWorst,
  overviewDaysOldestFirst,
  overviewLead,
} from '../src/features/admin-overview/presentation/plain-overview.ts';

const f = {
  money: (piasters: number) => `${Math.round(piasters / 100)} EGP`,
  count: (value: number) => String(value),
};

function day(dayKey: string, figures: Partial<DayFigures> = {}): DayFigures {
  return {
    day: dayKey,
    placed: 0,
    open: 0,
    delivered: 0,
    lost: 0,
    salesPiasters: 0,
    feesPiasters: 0,
    incomePiasters: 0,
    ...figures,
  };
}

function overview(days: DayFigures[]): AdminOverview {
  const [today] = days;
  return { today: today ?? day('2026-12-04'), recentDays: days, commissionPct: 20 };
}

const label = (dayKey: string) => `D${dayKey.slice(-2)}`;

test('the lead names today\'s orders, food sales and what Marketak keeps', () => {
  const lead = overviewLead(
    overview([day('2026-12-04', { placed: 24, salesPiasters: 185_000, incomePiasters: 6_200 })]),
    f,
  );
  assert.equal(lead.key, 'admin.plain.overview.lead');
  assert.equal(lead.vars.orders, '24');
  assert.equal(lead.vars.sales, '1850 EGP');
  assert.equal(lead.vars.kept, '62 EGP');
});

test('a quiet day says so instead of showing zeroes', () => {
  const lead = overviewLead(overview([day('2026-12-04')]), f);
  assert.equal(lead.key, 'admin.plain.overview.leadQuiet');
});

test('the strongest and weakest day are both named', () => {
  const named = overviewBestWorst(
    overview([
      day('2026-12-04', { placed: 4, salesPiasters: 40_000 }),
      day('2026-12-03', { placed: 9, salesPiasters: 90_000 }),
      day('2026-12-02', { placed: 2, salesPiasters: 15_000 }),
    ]),
    label,
    f,
  );
  assert.equal(named?.key, 'admin.plain.overview.bestWorst');
  assert.equal(named?.vars.best, 'D03');
  assert.equal(named?.vars.bestSales, '900 EGP');
  assert.equal(named?.vars.worst, 'D02');
  assert.equal(named?.vars.worstSales, '150 EGP');
});

test('one day with orders is not called best and worst', () => {
  const named = overviewBestWorst(
    overview([day('2026-12-04', { placed: 3, salesPiasters: 30_000 }), day('2026-12-03')]),
    label,
    f,
  );
  assert.equal(named?.key, 'admin.plain.overview.oneDay');
});

test('no day with orders has nothing to name', () => {
  assert.equal(overviewBestWorst(overview([day('2026-12-04')]), label, f), null);
});

test('the chart rows come oldest first', () => {
  const rows = overviewDaysOldestFirst(
    overview([day('2026-12-04'), day('2026-12-03'), day('2026-12-02')]),
  );
  assert.deepEqual(rows.map((row) => row.day), ['2026-12-02', '2026-12-03', '2026-12-04']);
});
