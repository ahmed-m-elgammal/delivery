import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  marginIsEmpty,
  parseCustomerTrend,
  parsePromoEffect,
  parseVendorMargin,
  promoIsEmpty,
  trendIsEmpty,
} from '../src/features/admin-growth/domain/growth.ts';

test('promo effect keeps cost, repeat rate and the no-promo baseline', () => {
  const effect = parsePromoEffect({
    period: '30d',
    window_days: 30,
    promos: [
      {
        promo_id: 'p1',
        code: 'WELCOME20',
        uses: '68',
        cost_piasters: '9520',
        customers: 52,
        orders_after: 71,
        repeat_customers: 31,
        repeat_rate: 59.6,
        baseline_repeat_rate: 41.2,
      },
    ],
    total: {
      cost: 9520,
      uses: 68,
      customers: 52,
      repeat_rate: 59.6,
      open_window_customers: 14,
      baseline_customers: 120,
      baseline_repeat_rate: 41.2,
    },
  });
  assert.equal(effect.windowDays, 30);
  assert.equal(effect.promos[0]?.code, 'WELCOME20');
  assert.equal(effect.promos[0]?.costPiasters, 9520);
  assert.equal(effect.promos[0]?.repeatRate, 59.6);
  assert.equal(effect.total.baselineRepeatRate, 41.2);
  assert.equal(effect.total.openWindowCustomers, 14);
  assert.equal(promoIsEmpty(effect), false);
});

test('a null repeat rate stays null, never zero', () => {
  const effect = parsePromoEffect({
    period: '7d',
    window_days: 30,
    promos: [
      {
        promo_id: 'p1',
        code: 'NEW',
        uses: 0,
        cost_piasters: 0,
        customers: 0,
        orders_after: 0,
        repeat_customers: 0,
        repeat_rate: null,
        baseline_repeat_rate: null,
      },
    ],
    total: {
      cost: 0,
      uses: 0,
      customers: 0,
      repeat_rate: null,
      open_window_customers: 0,
      baseline_customers: 0,
      baseline_repeat_rate: null,
    },
  });
  assert.equal(effect.promos[0]?.repeatRate, null);
  assert.equal(effect.total.repeatRate, null);
});

test('vendor margin keeps gmv, payable, commission and the platform margin', () => {
  const margin = parseVendorMargin({
    period: '30d',
    vendors: [
      {
        vendor_id: 'v1',
        name: { ar: 'أبو طارق', en: 'Abu Tarek' },
        gmv: 1_240_000,
        vendor_discount: 50_000,
        promo_discount: 4_100,
        payable: 1_190_000,
        refusal_food_paid: 1_800,
        commission_allocated: 62_000,
        platform_margin: 57_900,
      },
    ],
    top3: {
      vendors: [{ vendor_id: 'v1', name: { ar: 'أبو طارق', en: 'Abu Tarek' }, gmv: 1_240_000, commission_allocated: 62_000 }],
      gmv_share: 92.2,
      revenue_share: 92.2,
      rest_gmv_share: 7.8,
      rest_revenue_share: 7.8,
    },
  });
  assert.equal(margin.vendors[0]?.nameEn, 'Abu Tarek');
  assert.equal(margin.vendors[0]?.payablePiasters, 1_190_000);
  assert.equal(margin.vendors[0]?.platformMarginPiasters, 57_900);
  assert.equal(margin.top3.gmvShare, 92.2);
  assert.equal(marginIsEmpty(margin), false);
});

test('no sales in the window leave the top-3 shares null', () => {
  const margin = parseVendorMargin({
    period: 'today',
    vendors: [],
    top3: { vendors: [], gmv_share: null, revenue_share: null, rest_gmv_share: null, rest_revenue_share: null },
  });
  assert.equal(marginIsEmpty(margin), true);
  assert.equal(margin.top3.gmvShare, null);
  assert.equal(margin.top3.revenueShare, null);
});

test('customer trend keeps the by-day rows and the repeat windows', () => {
  const trend = parseCustomerTrend({
    period: '30d',
    by_day: [
      {
        day: '2026-12-04',
        orders: 23,
        customers: 21,
        new_customers: 6,
        repeat_orders: 17,
        aov: 16_500,
        aov_with_fee: 18_900,
        orders_per_active: 1.1,
      },
    ],
    totals: {
      orders: 140,
      customers: 96,
      new: 34,
      repeat: 106,
      repeat_rate_30d: 38.6,
      repeat_rate_60d: 51.2,
      new_open_30d: 9,
      aov: 16_500,
      aov_with_fee: 18_900,
      orders_per_active: 1.46,
    },
  });
  assert.equal(trend.byDay[0]?.newCustomers, 6);
  assert.equal(trend.byDay[0]?.aovPiasters, 16_500);
  assert.equal(trend.totals.repeatRate30d, 38.6);
  assert.equal(trend.totals.newOpen30d, 9);
  assert.equal(trendIsEmpty(trend), false);
});

test('no new customers leaves the repeat rates null', () => {
  const trend = parseCustomerTrend({
    period: 'today',
    by_day: [],
    totals: {
      orders: 0,
      customers: 0,
      new: 0,
      repeat: 0,
      repeat_rate_30d: null,
      repeat_rate_60d: null,
      new_open_30d: 0,
      aov: 0,
      aov_with_fee: 0,
      orders_per_active: 0,
    },
  });
  assert.equal(trend.totals.repeatRate30d, null);
  assert.equal(trend.totals.repeatRate60d, null);
  assert.equal(trendIsEmpty(trend), true);
});

test('the previous window is read from the same payload', () => {
  const effect = parsePromoEffect({
    period: '7d',
    window_days: 30,
    promos: [],
    total: { cost: 6200, uses: 3, customers: 2, repeat_rate: 54, baseline_repeat_rate: 41.2 },
    previous: {
      period: '7d',
      window_days: 30,
      promos: [],
      total: { cost: 4000, uses: 2, customers: 1, repeat_rate: 47.5, baseline_repeat_rate: 41.2 },
    },
  });
  assert.equal(effect.previous?.total.costPiasters, 4000);
  assert.equal(effect.previous?.total.repeatRate, 47.5);
  assert.equal(effect.total.costPiasters, 6200);
});

test('a payload without a previous block leaves it null, never zero', () => {
  const margin = parseVendorMargin({ period: '7d', vendors: [], top3: {} });
  assert.equal(margin.previous, null);
  const trend = parseCustomerTrend({ period: '7d', by_day: [], totals: {} });
  assert.equal(trend.previous, null);
});

test('the previous block of the trend and the margin parse like the current one', () => {
  const trend = parseCustomerTrend({
    period: '7d',
    by_day: [{ day: '2026-12-01', orders: 5, customers: 4, new: 2 }],
    totals: { orders: 5, customers: 4, new: 2, repeat: 3, aov: 2000 },
    previous: {
      period: '7d',
      by_day: [{ day: '2026-11-24', orders: 8, customers: 6, new: 3 }],
      totals: { orders: 8, customers: 6, new: 3, repeat: 5, aov: 1800 },
    },
  });
  assert.equal(trend.previous?.totals.orders, 8);
  assert.equal(trend.previous?.byDay[0]?.day, '2026-11-24');
  const margin = parseVendorMargin({
    period: '7d',
    vendors: [{ vendor_id: 'v1', name: { en: 'A' }, gmv: 1000, platform_margin: 100 }],
    top3: { gmv_share: 100 },
    previous: {
      period: '7d',
      vendors: [{ vendor_id: 'v1', name: { en: 'A' }, gmv: 800, platform_margin: 80 }],
      top3: { gmv_share: 100 },
    },
  });
  assert.equal(margin.previous?.vendors[0]?.gmvPiasters, 800);
  assert.equal(margin.previous?.vendors[0]?.platformMarginPiasters, 80);
});
