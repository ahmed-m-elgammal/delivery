// The arithmetic of the business-model journey, tested on its own. This proves
// the reconciliation can tell a balanced order from a leaky one; it does not
// prove anything about the backend, which only a run on the test project does.
import assert from 'node:assert/strict';
import test from 'node:test';

process.env.SUPABASE_URL = 'https://example.supabase.co';
process.env.SUPABASE_PUBLISHABLE_KEY = 'not-a-real-key';
process.env.SUPABASE_PROJECT_REF = 'example';
const { EARNING_KEYS, expectedLedgerRows, keysMentioning, reconcile } = await import(
  '../scripts/order-e2e/business-model-money.mjs'
);

// one 100.00 order, a 25.00 delivery fee, a 10% platform product promo, 25% commission
const order = {
  items: 10000,
  vendorDiscount: 0,
  promoDiscount: 1000,
  fee: 2500,
  deliveryDiscount: 0,
  commissionPct: 25,
};
const rowsOf = (list) => Object.fromEntries(list.map((r) => [r.entry_type, r]));
const worked = rowsOf(expectedLedgerRows(order));

test('the ledger rows are the fee rules, with their signs', () => {
  assert.deepEqual(
    { vendor: worked.vendor_food_due.amount, cash: worked.cash_collected.amount,
      earning: worked.rider_earning.amount, platform: worked.platform_fee.amount,
      promo: worked.promo_cost.amount },
    { vendor: 10000, cash: 11500, earning: -1875, platform: 625, promo: -1000 },
  );
  assert.equal(worked.cash_collected.account_type, 'rider');
  assert.equal(worked.rider_earning.account_type, 'rider');
  assert.equal(worked.platform_fee.account_type, 'platform');
  assert.equal(worked.promo_cost.account_type, 'platform');
});

test('a vendor-funded discount lowers the vendor share and the cash collected', () => {
  const r = rowsOf(expectedLedgerRows({ ...order, vendorDiscount: 500 }));
  assert.equal(r.vendor_food_due.amount, 9500);
  assert.equal(r.cash_collected.amount, 11000);
});

test('no promo means no promo_cost row', () => {
  const r = rowsOf(expectedLedgerRows({ ...order, promoDiscount: 0 }));
  assert.equal(r.promo_cost, undefined);
  assert.equal(Object.keys(r).length, 4);
});

test('a balanced order reconciles with every residual at zero', () => {
  const result = reconcile({
    charged: 11500,
    cashCollected: 11500,
    vendorFoodDue: 10000,
    riderEarning: 1875,
    platformFee: 625,
    promoCost: -1000,
    handIn: 9625,
  });
  assert.deepEqual(result, { residual: 0, cashResidual: 0, chargeVsCash: 0, ok: true });
});

// every way a piaster can go missing, and the exact size of the gap it leaves
for (const [what, figures, expectedGap] of [
  ['vendor paid one piaster too much', { vendorFoodDue: 10001 }, -1],
  ['rider earning one piaster short', { riderEarning: 1874 }, 1],
  ['platform cut one piaster too high', { platformFee: 626 }, -1],
  ['the promo the platform funded left off the books', { promoCost: 0 }, -1000],
]) {
  test(`the reconciliation catches ${what}`, () => {
    const result = reconcile({
      charged: 11500,
      cashCollected: 11500,
      vendorFoodDue: 10000,
      riderEarning: 1875,
      platformFee: 625,
      promoCost: -1000,
      handIn: 9625,
      ...figures,
    });
    assert.equal(result.residual, expectedGap);
    assert.equal(result.ok, false);
  });
}

test('the reconciliation catches a hand-in that does not match the cash held', () => {
  const result = reconcile({
    charged: 11500, cashCollected: 11500, vendorFoodDue: 10000,
    riderEarning: 1875, platformFee: 625, promoCost: -1000, handIn: 9624,
  });
  assert.equal(result.cashResidual, 1);
  assert.equal(result.ok, false);
});

test('the reconciliation catches a customer charged more than the rider collected', () => {
  const result = reconcile({
    charged: 11501, cashCollected: 11500, vendorFoodDue: 10000,
    riderEarning: 1875, platformFee: 625, promoCost: -1000, handIn: 9625,
  });
  assert.equal(result.chargeVsCash, 1);
  assert.equal(result.ok, false);
});

test('an earning field is found when a card carries one, and not when it does not', () => {
  assert.deepEqual(
    keysMentioning({ part_id: 'p', rider_earning_piasters: 1875 }, EARNING_KEYS),
    ['rider_earning_piasters'],
  );
  // the rider card as 0101 builds it: cash to collect and the fee, no earning
  assert.deepEqual(keysMentioning({
    part_id: 'p',
    items_piasters: 10000,
    delivery_fee_piasters: 2500,
    cash_to_collect_piasters: 11500,
    cash_piasters: 9000,
  }, EARNING_KEYS), []);
});
