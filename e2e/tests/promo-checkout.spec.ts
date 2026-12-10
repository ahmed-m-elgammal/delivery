// A promo code at checkout, and who pays for it.
//
// API legs only: the promo field lives in the customer app, which has no
// browser build here, so the code is priced and the order placed through the
// same RPCs the app calls. What is checked is the money chain: the code the cart
// prices is the discount the order takes, and a platform-funded promo lands in
// the ledger as a platform cost, never as a vendor's loss.
//
// The code is the fixture tools/seed_order_e2e.sh seeds: ten percent on
// products, platform funded, reusable so a re-run is not refused.
import { test, expect } from '@playwright/test';
import * as api from '../lib/api';
import { ledgerRowsForOrder } from '../lib/ledger';
import { settingsValues } from '../lib/settings';
import { commissionOf } from '../lib/fees';

const PROMO_CODE = 'E2E10';
const KITCHEN = 'ui-e2e-kitchen-1';

test.describe.configure({ mode: 'serial' });

test('a promo priced at checkout is the discount the order takes, and the platform carries it', async () => {
  api.assertTestProject();

  const customerToken = await api.signIn(api.need('E2E_CUSTOMER_EMAIL'), api.need('E2E_CUSTOMER_PASSWORD'));
  const adminToken = await api.signIn(api.need('E2E_ADMIN_EMAIL'), api.need('E2E_ADMIN_PASSWORD'));
  const addressId = await api.defaultAddressId(customerToken);
  const kitchen = await api.vendorFixture(KITCHEN);
  const commissionPct = Number((await settingsValues(['commission_pct'], adminToken)).commission_pct);

  const lines = [{ variant_id: kitchen.variantId, quantity: 1 }];
  let quoted: api.Quote;
  let priced: Awaited<ReturnType<typeof api.pricePromo>>;
  let orderId = '';
  let order: api.OrderRow;

  await test.step('API: the cart quotes without the code', async () => {
    quoted = await api.quoteCart(customerToken, addressId, lines);
    expect(quoted.items_total, 'the fixture item has a price to discount').toBeGreaterThan(0);
    expect(quoted.delivery_fee, 'the cart prices a delivery fee').toBeGreaterThan(0);
  });

  await test.step('API: the code prices against that cart', async () => {
    priced = await api.pricePromo(
      customerToken,
      PROMO_CODE,
      [{ vendor_id: kitchen.id, line_total: quoted.items_total }],
      quoted.delivery_fee,
    );
    expect(priced.valid, `the seeded code ${PROMO_CODE} prices`).toBe(true);
    expect(priced.funded_by, 'this code is the platform\'s cost, not a vendor\'s').toBe('platform');
    expect(Number(priced.discount_products), 'the code takes money off the food').toBeGreaterThan(0);
    expect(Number(priced.discount_delivery), 'this code is on products only, so the fee is untouched').toBe(0);
  });

  await test.step('API: the order takes exactly that discount, and the total is the cart total minus it', async () => {
    orderId = await api.placeOrderWithPromo(customerToken, addressId, kitchen.variantId, PROMO_CODE);
    order = await api.readOrder(orderId, customerToken);
    expect(order.promo_id, 'the order remembers the code').not.toBeNull();
    expect(order.items_total, 'the food is the food the cart quoted').toBe(quoted.items_total);
    expect(order.delivery_discount, 'nothing came off the fee').toBe(0);
    const partDiscount = order.order_parts.reduce((sum, part) => sum + Number(part.promo_discount), 0);
    expect(partDiscount, 'the promo discount on the order is the one the cart priced')
      .toBe(Number(priced.discount_products));
    expect(order.total_payable, 'the customer pays the cart total less the promo')
      .toBe(quoted.total - partDiscount);
  });

  await test.step('API: the kitchen marks it ready and the rider delivers it', async () => {
    await api.vendorWalk(order.order_parts.map((part) => part.id));
    await api.riderWalk(order.order_parts.map((part) => part.id), orderId, adminToken);
    const after = await api.readOrder(orderId, customerToken);
    expect(after.derived_status, 'the order is delivered').toBe('delivered');
  });

  await test.step('API: the ledger puts the discount on the platform, not on the vendor', async () => {
    const rows = await ledgerRowsForOrder(orderId, adminToken);
    const promoDiscount = order.order_parts.reduce((sum, part) => sum + Number(part.promo_discount), 0);

    const cost = rows.filter((row) => row.entry_type === 'promo_cost');
    expect(cost.length, 'a platform-funded promo is one platform cost').toBe(1);
    expect(cost[0].account_type, 'the cost sits on the platform account').toBe('platform');
    expect(cost[0].amount, 'the platform carries the discount it funded').toBe(-(promoDiscount + Number(order.delivery_discount)));

    for (const part of order.order_parts) {
      const due = rows.find((row) => row.entry_type === 'vendor_food_due' && row.account_id === part.vendor_id);
      expect(due?.amount, 'the vendor is paid its food in full: the promo is not its loss')
        .toBe(Number(part.items_total) - Number(part.vendor_discount));
    }

    const platform = rows.filter((row) => row.entry_type === 'platform_fee');
    expect(platform.length, 'one commission entry').toBe(1);
    expect(platform[0].amount, 'the commission comes off the fee, which the promo did not touch')
      .toBe(commissionOf(Number(order.delivery_fee_total), commissionPct));

    const cash = rows.filter((row) => row.entry_type === 'cash_collected')
      .reduce((sum, row) => sum + Number(row.amount), 0);
    expect(cash, 'the rider collected what the customer actually paid').toBe(Number(order.total_payable));

    // the books balance: what the rider collected equals what the vendors, the
    // rider and the platform are owed, once the platform's promo cost is counted
    const riderEarning = rows.find((row) => row.entry_type === 'rider_earning');
    const vendorDue = rows.filter((row) => row.entry_type === 'vendor_food_due')
      .reduce((sum, row) => sum + Number(row.amount), 0);
    // the rider holds the cash; the food owed, the platform's commission and its
    // promo cost come out of it, and the rider's own earning is the rest
    const balanced = vendorDue + Number(platform[0].amount) + Number(cost[0].amount)
      - Number(riderEarning?.amount);
    expect(balanced, 'the ledger balances to the cash the rider collected').toBe(cash);
  });
});
