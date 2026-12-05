import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  parseRevenue,
  type CashPosition,
  type Revenue,
  type RiderEconomics,
} from '../src/features/admin-analytics/domain/analytics.ts';
import {
  cashLead,
  cashWorstHolder,
  revenueBestDay,
  revenueLead,
  ridersLead,
} from '../src/features/admin-analytics/presentation/plain-analytics.ts';
import { enAnalytics } from '../src/i18n/en-analytics.ts';
import { arAnalytics } from '../src/i18n/ar-analytics.ts';
import { enAnalyticsPlain } from '../src/i18n/en-analytics-plain.ts';
import { arAnalyticsPlain } from '../src/i18n/ar-analytics-plain.ts';
import { arCountsPlural } from '../src/i18n/ar-counts-plural.ts';
import { enCountsPlural } from '../src/i18n/en-counts-plural.ts';
import { countNoun as countNounOf } from '../src/features/admin-ops/domain/counts-copy.ts';


const fmt = {
  money: (piasters: number) => `${piasters / 100} EGP`,
  count: (value: number) => String(value),
  countNoun: (value: number, noun: 'rider' | 'delivery' | 'hour') =>
    countNounOf(tIn('en'), 'en', value, noun),
};
const countsDicts: Record<string, Record<string, string>> = { ar: arCountsPlural, en: enCountsPlural };
function tIn(locale: 'ar' | 'en') {
  return (key: string, vars: Record<string, string | number> = {}) =>
    (countsDicts[locale][key] ?? key).replace(/\{(\w+)\}/g, (_, k: string) => String(vars[k] ?? ''));
}


function revenueOf(over: Partial<Revenue>): Revenue {
  return {
    period: '7d',
    fromAt: '2026-11-28T00:00:00Z',
    toAt: '2026-12-04T00:00:00Z',
    commissionPiasters: 0,
    promoCostPiasters: 0,
    netPiasters: 0,
    deliveryFeesPiasters: 0,
    riderEarningsPiasters: 0,
    refusalCommissionPiasters: 0,
    ownRiderFeesUnrecordedPiasters: 0,
    held: 0,
    byDay: [],
    previous: null,
    ...over,
  };
}

test('the money sentence states what was kept and what the discounts cost', () => {
  const lead = revenueLead(revenueOf({ netPiasters: 45_000, promoCostPiasters: -6_200 }), fmt);
  assert.equal(lead.key, 'admin.plain.analytics.revenue.lead');
  assert.deepEqual(lead.vars, { net: '450 EGP', discounts: '62 EGP' });
});

test('the best day is named only when there are days to compare', () => {
  const twoDays = revenueOf({
    byDay: [
      { day: '2026-12-01', commissionPiasters: 1000, promoCostPiasters: 0, netPiasters: 1000 },
      { day: '2026-12-02', commissionPiasters: 3000, promoCostPiasters: 0, netPiasters: 3000 },
    ],
  });
  const named = revenueBestDay(twoDays, (day) => day, fmt);
  assert.ok(named);
  assert.equal(named.key, 'admin.plain.analytics.revenue.bestDay');
  assert.deepEqual(named.vars, { day: '2026-12-02', net: '30 EGP' });
  assert.equal(revenueBestDay(revenueOf({ byDay: twoDays.byDay.slice(0, 1) }), (day) => day, fmt), null);
});

test('a window that lost money names no best day', () => {
  const losing = revenueOf({
    byDay: [
      { day: '2026-12-01', commissionPiasters: 0, promoCostPiasters: -500, netPiasters: -500 },
      { day: '2026-12-02', commissionPiasters: 0, promoCostPiasters: -900, netPiasters: -900 },
    ],
  });
  assert.equal(revenueBestDay(losing, (day) => day, fmt), null);
});

function cashOf(over: Partial<CashPosition>): CashPosition {
  return {
    asOf: '2026-12-04T18:00:00Z',
    riders: [],
    vendors: [],
    customers: { debtPiasters: 0, count: 0, oldestAt: null },
    totals: { riderCashPiasters: 0, vendorOwedPiasters: 0, customerDebtPiasters: 0 },
    atRisk: {
      ageHours: 48,
      riderCashPiasters: 0,
      customerDebtPiasters: 0,
      totalPiasters: 0,
      vendorOwedMemoPiasters: 0,
    },
    ...over,
  };
}

test('the cash sentence says how much riders hold and how much is late', () => {
  const lead = cashLead(
    cashOf({
      totals: { riderCashPiasters: 720_000, vendorOwedPiasters: 0, customerDebtPiasters: 0 },
      atRisk: { ageHours: 48, riderCashPiasters: 210_000, customerDebtPiasters: 0, totalPiasters: 210_000, vendorOwedMemoPiasters: 0 },
    }),
    fmt,
  );
  assert.equal(lead.key, 'admin.plain.analytics.cash.lead');
  assert.deepEqual(lead.vars, { riders: '7200 EGP', late: '2100 EGP', hours: '48 hours' });
});

test('the rider holding the most cash is named, and nobody is named when the till is empty', () => {
  const cash = cashOf({
    riders: [
      { riderId: 'r1', name: 'Ahmed', phone: null, balancePiasters: 3000, oldestAt: null, ageHours: 5, openParts: 2 },
      { riderId: 'r2', name: 'Mostafa', phone: null, balancePiasters: 9000, oldestAt: null, ageHours: 60, openParts: 4 },
    ],
  });
  const named = cashWorstHolder(cash, fmt);
  assert.ok(named);
  assert.deepEqual(named.vars, { name: 'Mostafa', balance: '90 EGP' });
  assert.equal(cashWorstHolder(cashOf({}), fmt), null);
});

test('the rider sentence adds up deliveries, pay and what was kept', () => {
  const economics: RiderEconomics = {
    period: '7d',
    riders: [
      {
        riderId: 'r1',
        name: 'Ahmed',
        deliveries: 12,
        feeOrders: 10,
        feesCollectedPiasters: 60_000,
        earningsPiasters: 40_000,
        commissionPiasters: 20_000,
        avgFeePiasters: 6000,
        avgEarningPiasters: 4000,
        cashHeldPiasters: 0,
      },
      {
        riderId: 'r2',
        name: 'Mostafa',
        deliveries: 8,
        feeOrders: 6,
        feesCollectedPiasters: 30_000,
        earningsPiasters: 20_000,
        commissionPiasters: 10_000,
        avgFeePiasters: 5000,
        avgEarningPiasters: 3300,
        cashHeldPiasters: 0,
      },
    ],
  };
  const lead = ridersLead(economics, fmt, tIn('en'), 'en');
  assert.equal(lead.key, 'admin.plain.analytics.riders.lead');
  assert.deepEqual(lead.vars, {
    ridersClause: '2 platform riders made 20 deliveries and earned 600 EGP',
    kept: '300 EGP',
  });
});

test('the money copy uses no jargon', () => {
  const banned = [/\\bGMV\\b/i, /baseline/i, /repeat rate/i, /platform margin/i, /\\bcommission\\b/i, /derived/i, /net revenue/i];
  const dictionaries: Record<string, Record<string, string>> = {
    enAnalytics,
    arAnalytics,
    enAnalyticsPlain,
    arAnalyticsPlain,
  };
  for (const [name, dictionary] of Object.entries(dictionaries)) {
    for (const [key, value] of Object.entries(dictionary)) {
      for (const pattern of banned) {
        assert.equal(pattern.test(value), false, `${name} ${key} uses jargon: ${value}`);
      }
      for (const word of ['GMV', 'العمولة', 'هامش المنصة']) {
        assert.equal(value.includes(word), false, `${name} ${key} uses jargon: ${value}`);
      }
    }
  }
});

test('every money sentence exists in both languages', () => {
  assert.deepEqual(Object.keys(enAnalyticsPlain).sort(), Object.keys(arAnalyticsPlain).sort());
});

test('revenue reads the previous window, and leaves it null when the server sends none', () => {
  const withPrevious = parseRevenue({
    period: '7d',
    commission: 5000,
    net: 4200,
    by_day: [],
    previous: { period: '7d', commission: 4000, net: 3400, by_day: [] },
  });
  assert.equal(withPrevious.netPiasters, 4200);
  assert.equal(withPrevious.previous?.netPiasters, 3400);
  assert.equal(withPrevious.previous?.commissionPiasters, 4000);
  assert.equal(parseRevenue({ period: '7d', commission: 5000, net: 4200 }).previous, null);
});
