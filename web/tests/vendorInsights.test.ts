import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createSupabaseInsightsRepository } from '../src/features/vendor-insights/data/insights-repository.ts';
import { barPercent, itemName, parseInsights } from '../src/features/vendor-insights/domain/insights.ts';

const BODY = {
  received: 4, orders: 2, sales: '15000', avg_basket: '7500', rejected: 1, cancelled: 1,
  reject_rate: '25.0', cancel_rate: 25,
  top_items: [{ item_id: 'a', name: { en: 'Shawarma' }, quantity: 3, sales: 11000 }],
  by_hour: [{ hour: 10, orders: 1, sales: 10000 }, { hour: 22, orders: 1, sales: 5000 }],
  by_weekday: [{ dow: 3, orders: 2, sales: 15000 }],
};

test('the read keeps the numbers and fills every hour and weekday', () => {
  const insights = parseInsights(BODY);
  assert.equal(insights.salesPiasters, 15000);
  assert.equal(insights.avgBasketPiasters, 7500);
  assert.equal(insights.rejectRate, 25);
  assert.equal(insights.byHour.length, 24);
  assert.equal(insights.byHour[22]?.orders, 1);
  assert.equal(insights.byHour[3]?.orders, 0);
  assert.equal(insights.byWeekday.length, 7);
  assert.equal(insights.byWeekday[3]?.salesPiasters, 15000);
});

test('an empty read is zeros, and the rates stay null', () => {
  const insights = parseInsights({ reject_rate: null, cancel_rate: null });
  assert.equal(insights.received, 0);
  assert.equal(insights.rejectRate, null);
  assert.equal(insights.cancelRate, null);
  assert.deepEqual(insights.topItems, []);
});

test('an item name falls back to the other language', () => {
  const [item] = parseInsights(BODY).topItems;
  assert.equal(itemName(item!, 'ar'), 'Shawarma');
  assert.equal(itemName({ ...item!, nameAr: 'شاورما' }, 'ar'), 'شاورما');
});

test('bars scale to the tallest and never vanish', () => {
  assert.equal(barPercent(0, 10), 0);
  assert.equal(barPercent(10, 10), 100);
  assert.equal(barPercent(1, 1000), 4);
});

test('the repository asks for the vendor and the period', async () => {
  let args: unknown;
  const client = {
    rpc: async (name: string, params: unknown) => {
      args = [name, params];
      return { data: BODY, error: null };
    },
  } as unknown as SupabaseClient;
  const got = await createSupabaseInsightsRepository(client).read('v1', '30d');
  assert.deepEqual(args, ['vendor_sales_insights', { p_vendor: 'v1', p_period: '30d' }]);
  assert.equal(got.orders, 2);
});
