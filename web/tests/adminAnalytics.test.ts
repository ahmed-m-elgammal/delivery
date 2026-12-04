import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  analyticsFailureFor,
  cashIsEmpty,
  parseCashPosition,
  parseRevenue,
  parseRiderEconomics,
  revenueIsEmpty,
} from '../src/features/admin-analytics/domain/analytics.ts';

const CASH = {
  as_of: '2026-12-04T14:00:00.000Z',
  riders: [
    {
      rider_id: 'r1',
      name: 'Tarek',
      phone: '+201000000011',
      balance: 41250,
      oldest_at: '2026-12-02T10:00:00.000Z',
      age_hours: 52.0,
      open_parts: 1,
    },
    { rider_id: 'r2', name: 'Hany', phone: null, balance: '18900', oldest_at: null, age_hours: null, open_parts: 0 },
  ],
  vendors: [
    { vendor_id: 'v1', name: { ar: 'أبو طارق', en: 'Abu Tarek' }, balance: 92400, oldest_at: null, age_hours: null },
    { vendor_id: 'v2', name: { ar: 'ماركت السلام' }, balance: 100, oldest_at: null, age_hours: null },
  ],
  customers: { debt: 7500, count: 2, oldest_at: null },
  totals: { rider_cash: 60150, vendor_owed: 92500, customer_debt: 7500 },
  at_risk: { age_hours: 24, rider_cash: 41250, customer_debt: 7500, total: 48750, vendor_owed_memo: 92500 },
};

test('a cash position keeps its riders, vendors and risk split', () => {
  const cash = parseCashPosition(CASH);
  assert.equal(cash.riders.length, 2);
  assert.equal(cash.riders[0]?.balancePiasters, 41250);
  assert.equal(cash.riders[0]?.ageHours, 52);
  assert.equal(cash.riders[1]?.balancePiasters, 18900, 'a bigint that arrives as a string still reads');
  assert.equal(cash.riders[1]?.ageHours, null);
  assert.equal(cash.riders[1]?.phone, null);
  assert.equal(cash.vendors[0]?.nameEn, 'Abu Tarek');
  assert.equal(cash.vendors[1]?.nameEn, 'ماركت السلام', 'a vendor with only Arabic falls back to it');
  assert.equal(cash.atRisk.totalPiasters, 48750);
  assert.equal(cash.atRisk.vendorOwedMemoPiasters, 92500);
  assert.equal(cashIsEmpty(cash), false);
});

test('an empty ledger reads as an empty position, not as zeros on cards', () => {
  const empty = parseCashPosition({ totals: {}, at_risk: {}, customers: {} });
  assert.deepEqual(empty.riders, []);
  assert.deepEqual(empty.vendors, []);
  assert.equal(empty.customers.debtPiasters, 0);
  assert.equal(cashIsEmpty(empty), true);
});

test('revenue carries the memos and the day series', () => {
  const revenue = parseRevenue({
    period: '7d',
    from_at: '2026-11-28T00:00:00.000Z',
    to_at: '2026-12-04T14:00:00.000Z',
    commission: 37700,
    promo_cost: -3500,
    net: 34200,
    delivery_fees: 123800,
    rider_earnings: 86100,
    refusal_commission: 4100,
    own_rider_fees_unrecorded: 9800,
    held: 2,
    by_day: [{ day: '2026-12-04', commission: 12300, promo_cost: -2000, net: 10300 }],
  });
  assert.equal(revenue.netPiasters, 34200);
  assert.equal(revenue.promoCostPiasters, -3500, 'a promo cost stays negative');
  assert.equal(revenue.refusalCommissionPiasters, 4100);
  assert.equal(revenue.ownRiderFeesUnrecordedPiasters, 9800);
  assert.equal(revenue.held, 2);
  assert.equal(revenue.byDay[0]?.netPiasters, 10300);
  assert.equal(revenueIsEmpty(revenue), false);
});

test('a window with no ledger rows reads as empty', () => {
  const quiet = parseRevenue({ period: 'today', by_day: [{ day: '2026-12-04', commission: 0, promo_cost: 0, net: 0 }] });
  assert.equal(revenueIsEmpty(quiet), true);
  assert.equal(parseRiderEconomics({ period: 'today', riders: [] }).riders.length, 0);
});

test('rider economics rows keep the averages and the cash held', () => {
  const economics = parseRiderEconomics({
    period: '30d',
    riders: [
      {
        rider_id: 'r1',
        name: 'Tarek',
        deliveries: 34,
        fee_orders: 33,
        fees_collected: 118800,
        earnings: 89100,
        commission: 29700,
        avg_fee: 3600,
        avg_earning: 2700,
        cash_held: 41250,
      },
    ],
  });
  const row = economics.riders[0];
  assert.equal(row?.deliveries, 34);
  assert.equal(row?.feesCollectedPiasters, 118800);
  assert.equal(row?.avgEarningPiasters, 2700);
  assert.equal(row?.cashHeldPiasters, 41250);
});

test('server failures are worded by the screen, never printed raw', () => {
  assert.equal(analyticsFailureFor({ code: '42501', message: 'permission denied' }), 'notAllowed');
  assert.equal(analyticsFailureFor({ code: 'P0001', message: 'admin_kpi:invalid_period' }), 'badPeriod');
  assert.equal(analyticsFailureFor({ code: 'P0001', message: 'admin_orders:not_admin' }), 'notAllowed');
  assert.equal(analyticsFailureFor({ code: 'P0001', message: 'admin_orders:not_signed_in' }), 'notAllowed');
  assert.equal(analyticsFailureFor({ code: 'XX000', message: 'boom' }), 'failed');
  assert.equal(analyticsFailureFor(null), 'failed');
});
