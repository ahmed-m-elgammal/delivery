import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  areaPath,
  barPercent,
  deltaPercent,
  linePath,
  niceMax,
  plotPoints,
} from '../src/components/charts/chart-scale.ts';
import { compareWindows } from '../src/features/admin-growth/domain/trend-compare.ts';
import type { CustomerTrend, PromoEffect, VendorMargin } from '../src/features/admin-growth/domain/growth.ts';
import {
  marginLead,
  marginNamed,
  promoLead,
  promoNamed,
  trendLead,
} from '../src/features/admin-growth/presentation/plain-text.ts';
import { enGrowth } from '../src/i18n/en-growth.ts';
import { arGrowth } from '../src/i18n/ar-growth.ts';
import { enCharts } from '../src/i18n/en-charts.ts';
import { arCharts } from '../src/i18n/ar-charts.ts';
import { enPlain } from '../src/i18n/en-plain.ts';
import { arPlain } from '../src/i18n/ar-plain.ts';

test('the axis maximum rounds up to a readable number', () => {
  assert.equal(niceMax(0), 1);
  assert.equal(niceMax(-5), 1);
  assert.equal(niceMax(1), 1);
  assert.equal(niceMax(9), 10);
  assert.equal(niceMax(23), 25);
  assert.equal(niceMax(1400), 1500);
  assert.equal(niceMax(30), 30);
  assert.equal(niceMax(31), 40);
  assert.equal(niceMax(0.4), 0.4);
});

test('points run from the start edge to the end edge inside the inset', () => {
  const points = plotPoints([0, 50, 100], 100, 100, 50, 5);
  assert.equal(points.length, 3);
  assert.equal(points[0]?.x, 5);
  assert.equal(points[2]?.x, 95);
  assert.equal(points[0]?.y, 45);
  assert.equal(points[2]?.y, 5);
});

test('a single point sits in the middle instead of dividing by zero', () => {
  const points = plotPoints([7], 10, 100, 50, 5);
  assert.equal(points.length, 1);
  assert.equal(points[0]?.x, 50);
});

test('no points means nothing to draw', () => {
  assert.equal(linePath([]), '');
  assert.equal(areaPath([], 40), '');
  assert.deepEqual(plotPoints([], 10, 100, 50, 5), []);
});

test('the area closes back down to the baseline', () => {
  const points = plotPoints([10, 20], 20, 100, 50, 5);
  const path = areaPath(points, 45);
  assert.ok(path.startsWith('M'));
  assert.ok(path.endsWith('Z'));
  assert.ok(path.includes('L95 45'));
});

test('a change needs something to change from', () => {
  assert.equal(deltaPercent(120, 100), 20);
  assert.equal(deltaPercent(80, 100), -20);
  assert.equal(deltaPercent(5, 0), null);
  assert.equal(deltaPercent(0, 0), null);
});

test('a bar never spills past its track', () => {
  assert.equal(barPercent(50, 100), 50);
  assert.equal(barPercent(150, 100), 100);
  assert.equal(barPercent(-5, 100), 0);
  assert.equal(barPercent(5, 0), 0);
});

function days(values: number[]) {
  return values.map((orders, index) => ({ day: `2026-11-${index + 1}`, orders }));
}

test('the last week is compared with the week before it', () => {
  // newest first: seven days of 10, then seven days of 5
  const rows = days([...Array(7).fill(10), ...Array(7).fill(5)]);
  const compare = compareWindows(rows, (row) => row.orders, 7);
  assert.ok(compare);
  assert.equal(compare.current, 70);
  assert.equal(compare.previous, 35);
  assert.equal(compare.change, 100);
});

test('a mean comparison divides by the days it compared', () => {
  const rows = days([...Array(7).fill(30), ...Array(7).fill(20)]);
  const compare = compareWindows(rows, (row) => row.orders, 7, 'mean');
  assert.ok(compare);
  assert.equal(compare.current, 30);
  assert.equal(compare.previous, 20);
  assert.equal(compare.change, 50);
});

test('a short window invents no comparison', () => {
  assert.equal(compareWindows(days([1, 2, 3, 4, 5, 6, 7]), (row) => row.orders, 7), null);
  assert.equal(compareWindows(days([]), (row) => row.orders, 7), null);
});

test('a zero earlier window has no percentage', () => {
  const rows = days([...Array(7).fill(4), ...Array(7).fill(0)]);
  const compare = compareWindows(rows, (row) => row.orders, 7);
  assert.ok(compare);
  assert.equal(compare.change, null);
});

// --- the plain-language layer -------------------------------------------------

const fmt = {
  money: (piasters: number) => `${piasters / 100} EGP`,
  rate: (value: number | null) => (value === null ? 'needs data' : `${value}%`),
  count: (value: number) => String(value),
};

function promoRow(code: string, customers: number, repeatRate: number | null): PromoEffect['promos'][number] {
  return {
    promoId: code,
    code,
    uses: 10,
    costPiasters: 1000,
    customers,
    ordersAfter: 0,
    repeatCustomers: 0,
    repeatRate,
    baselineRepeatRate: 41.2,
  };
}

function promoOf(rows: PromoEffect['promos'], total: Partial<PromoEffect['total']>): PromoEffect {
  return {
    period: '7d',
    windowDays: 30,
    promos: rows,
    total: {
      costPiasters: 0,
      uses: 0,
      customers: 0,
      repeatRate: null,
      openWindowCustomers: 0,
      baselineCustomers: 0,
      baselineRepeatRate: null,
      ...total,
    },
  };
}

function marginRow(name: string, gmv: number, keep: number): VendorMargin['vendors'][number] {
  return {
    vendorId: name,
    nameAr: name,
    nameEn: name,
    gmvPiasters: gmv,
    vendorDiscountPiasters: 0,
    promoDiscountPiasters: 0,
    payablePiasters: gmv,
    refusalFoodPaidPiasters: 0,
    commissionAllocatedPiasters: keep,
    platformMarginPiasters: keep,
  };
}

function marginOf(rows: VendorMargin['vendors'], gmvShare: number | null): VendorMargin {
  return {
    period: '7d',
    vendors: rows,
    top3: { vendors: [], gmvShare, revenueShare: null, restGmvShare: null, restRevenueShare: null },
  };
}

function trendOf(totals: Partial<CustomerTrend['totals']>): CustomerTrend {
  return {
    period: '7d',
    byDay: [],
    totals: {
      orders: 0,
      customers: 0,
      newCustomers: 0,
      repeatOrders: 0,
      repeatRate30d: null,
      repeatRate60d: null,
      newOpen30d: 0,
      aovPiasters: 0,
      aovWithFeePiasters: 0,
      ordersPerActive: 0,
      ...totals,
    },
  };
}

test('the promo sentence states what the discounts cost and how many came back', () => {
  const lead = promoLead(promoOf([], { costPiasters: 62_000, repeatRate: 54 }), fmt);
  assert.equal(lead.key, 'admin.plain.promo.lead');
  assert.deepEqual(lead.vars, { cost: '620 EGP', rate: '54%' });
});

test('a promo with no history says so instead of quoting a rate', () => {
  const lead = promoLead(promoOf([], { costPiasters: 62_000, repeatRate: null }), fmt);
  assert.equal(lead.key, 'admin.plain.promo.leadNoRate');
  assert.deepEqual(lead.vars, { cost: '620 EGP' });
});

test('the best and the weakest promo are named by their codes', () => {
  const promo = promoOf([promoRow('WELCOME20', 52, 59.6), promoRow('WEEKEND50', 11, 27.3)], {});
  const named = promoNamed(promo, fmt);
  assert.ok(named);
  assert.equal(named.key, 'admin.plain.promo.bestWorst');
  assert.deepEqual(named.vars, { best: 'WELCOME20', bestRate: '59.6%', worst: 'WEEKEND50', worstRate: '27.3%' });
});

test('a promo nobody used is not ranked, and one rated promo is named alone', () => {
  const promo = promoOf([promoRow('WELCOME20', 52, 59.6), promoRow('UNUSED', 0, null)], {});
  const named = promoNamed(promo, fmt);
  assert.ok(named);
  assert.equal(named.key, 'admin.plain.promo.one');
  assert.deepEqual(named.vars, { code: 'WELCOME20', rate: '59.6%' });
});

test('no rated promo means no naming line', () => {
  assert.equal(promoNamed(promoOf([promoRow('UNUSED', 0, null)], {}), fmt), null);
});

test('the vendor sentence adds up the sales and names the top three share', () => {
  const margin = marginOf([marginRow('Alpha', 200_000, 20_000), marginRow('Beta', 400_000, 40_000)], 71.4);
  const lead = marginLead(margin, fmt);
  assert.equal(lead.key, 'admin.plain.margin.lead');
  assert.deepEqual(lead.vars, { sales: '6000 EGP', share: '71.4%' });
});

test('a window with no share says the sales without one', () => {
  const lead = marginLead(marginOf([marginRow('Alpha', 200_000, 20_000)], null), fmt);
  assert.equal(lead.key, 'admin.plain.margin.leadNoShare');
  assert.deepEqual(lead.vars, { sales: '2000 EGP' });
});

test('the biggest seller is named with what is kept, and the smallest too', () => {
  const margin = marginOf(
    [marginRow('Alpha', 200_000, 20_000), marginRow('Beta', 400_000, 40_000)],
    71.4,
  );
  const named = marginNamed(margin, (row) => row.nameEn, fmt);
  assert.ok(named);
  assert.equal(named.key, 'admin.plain.margin.bestWorst');
  assert.deepEqual(named.vars, {
    best: 'Beta',
    bestSales: '4000 EGP',
    bestKeep: '400 EGP',
    worst: 'Alpha',
    worstSales: '2000 EGP',
  });
});

test('one vendor gets the one-vendor sentence', () => {
  const named = marginNamed(marginOf([marginRow('Alpha', 200_000, 20_000)], 100), (row) => row.nameEn, fmt);
  assert.ok(named);
  assert.equal(named.key, 'admin.plain.margin.one');
  assert.deepEqual(named.vars, { best: 'Alpha', bestSales: '2000 EGP', bestKeep: '200 EGP' });
});

test('the trend sentence counts orders, customers and new customers', () => {
  const lead = trendLead(trendOf({ orders: 412, customers: 268, newCustomers: 91 }), fmt);
  assert.equal(lead.key, 'admin.plain.trend.lead');
  assert.deepEqual(lead.vars, { orders: '412', customers: '268', newCount: '91' });
});

test('no growth copy uses the jargon words Ali called out', () => {
  const banned = [/\bGMV\b/i, /baseline/i, /repeat rate/i, /platform margin/i, /\bcommission\b/i, /derived/i];
  const arabicBanned = ['GMV', 'العمولة', 'معدل العودة', 'هامش المنصة', 'الأساس'];
  const dictionaries: Record<string, Record<string, string>> = {
    enGrowth,
    arGrowth,
    enCharts,
    arCharts,
    enPlain,
    arPlain,
  };
  for (const [name, dictionary] of Object.entries(dictionaries)) {
    for (const [key, value] of Object.entries(dictionary)) {
      for (const pattern of banned) {
        assert.equal(pattern.test(value), false, `${name} ${key} uses jargon: ${value}`);
      }
      for (const word of arabicBanned) {
        assert.equal(value.includes(word), false, `${name} ${key} uses jargon: ${value}`);
      }
    }
  }
});

test('every plain sentence exists in both languages', () => {
  assert.deepEqual(Object.keys(enPlain).sort(), Object.keys(arPlain).sort());
});
