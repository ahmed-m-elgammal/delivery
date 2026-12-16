import assert from 'node:assert/strict';
import { test } from 'node:test';
import { summarizeDay, type OverviewOrder } from '../src/features/admin-overview/domain/overview.ts';
import { moneySplit, platformTake, vendorDue } from '../src/features/admin-overview/domain/overview-insight.ts';
import { parseOverview } from '../src/features/admin-overview/data/supabase-overview-repository.ts';

/** A delivered platform-rider order that carries a vendor-funded discount and a
 *  platform-funded promo, the case that made the split lie (0028). */
const discounted: OverviewOrder = {
  id: 'o-1',
  day: '2026-12-04',
  status: 'delivered',
  fulfilment: 'delivery',
  deliveryMode: 'platform_riders',
  itemsPiasters: 20000,
  deliveryFeePiasters: 4000,
  vendorDiscountPiasters: 2500,
  promoCostPiasters: 1000,
};

const plain: OverviewOrder = {
  id: 'o-2',
  day: '2026-12-04',
  status: 'delivered',
  fulfilment: 'delivery',
  deliveryMode: 'platform_riders',
  itemsPiasters: 10000,
  deliveryFeePiasters: 2000,
};

test('the vendors are owed the food total less the discounts they funded', () => {
  const day = summarizeDay([discounted, plain], '2026-12-04', 25);
  assert.equal(day.salesPiasters, 30000);
  assert.equal(day.vendorDiscountPiasters, 2500);
  assert.equal(vendorDue(day), 27500);
});

test('the platform keeps commission less what it funded in promos', () => {
  const day = summarizeDay([discounted, plain], '2026-12-04', 25);
  assert.equal(day.incomePiasters, 1500); // 25% of 6000 in fees
  assert.equal(day.promoCostPiasters, 1000);
  assert.equal(platformTake(day), 500);
});

test('the three segments add up to what the customers paid', () => {
  const day = summarizeDay([discounted, plain], '2026-12-04', 25);
  const split = moneySplit(day);
  // vendors keep the food less their discount, riders the rest of the fee, the
  // platform its commission less the promo it funded
  assert.equal(split.vendors, 27500);
  assert.equal(split.riders, 4500);
  assert.equal(split.marketak, 500);
  const customersPaid = 30000 - 2500 + 6000 - 1000;
  assert.equal(split.total, customersPaid);
});

test('an order with no discount reads exactly as it did before 0193', () => {
  const day = summarizeDay([plain], '2026-12-04', 25);
  const split = moneySplit(day);
  assert.equal(split.vendors, 10000);
  assert.equal(split.riders, 1500);
  assert.equal(split.marketak, 500);
});

test('the server row feeds the same figures, and an older server omits them safely', () => {
  const withDiscounts = parseOverview({
    commission_pct: 25,
    today: '2026-12-04',
    days: [
      {
        day: '2026-12-04',
        placed: 2,
        open: 0,
        delivered: 2,
        lost: 0,
        sales: 30000,
        fees: 6000,
        income: 1500,
        vendor_discount: 2500,
        promo_cost: 1000,
      },
    ],
  });
  assert.equal(withDiscounts.today.vendorDiscountPiasters, 2500);
  assert.equal(moneySplit(withDiscounts.today).total, 32500);

  const older = parseOverview({
    commission_pct: 25,
    today: '2026-12-04',
    days: [
      { day: '2026-12-04', placed: 1, open: 0, delivered: 1, lost: 0, sales: 10000, fees: 2000, income: 500 },
    ],
  });
  assert.equal(older.today.vendorDiscountPiasters, 0);
  assert.equal(older.today.promoCostPiasters, 0);
  assert.equal(moneySplit(older.today).total, 12000);
});
