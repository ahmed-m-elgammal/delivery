// The money, where it is decided and where it is shown.
//
// API legs: the cart quote (the number the customer app shows before checkout),
// the charge, and the ledger rows the delivery writes. UI leg: the fee formula
// is switched in the admin settings screen and switched back, so that change is
// made where a person makes it, and the quote is read again after it.
//
// The three vendor cart is the smallest one where the additive and the
// compounding formulas give different numbers, which is what makes the switch
// observable at all.
import { test, expect } from '@playwright/test';
import { t } from '../lib/strings';
import * as api from '../lib/api';
import { ledgerRowsForOrder } from '../lib/ledger';
import { setSetting, settingsValues } from '../lib/settings';
import { expectedDeliveryFee, commissionOf, type FeeSettings } from '../lib/fees';
import { signInThroughTheForm } from '../lib/session';

const KEYS = [
  'delivery_fee_mode', 'base_delivery_fee', 'per_km_rate', 'distance_factor',
  'extra_vendor_fee_pct', 'fee_formula', 'vendor_gap_km', 'delivery_fee_rounding',
  'delivery_range_km', 'out_of_range_rule', 'out_of_range_per_km_rate',
  'commission_pct', 'max_vendors_per_cart', 'multi_vendor_cart_enabled',
];

test.describe.configure({ mode: 'serial' });

test('the multi-vendor fee the cart shows is the fee the server charges, under either formula', async ({ browser }) => {
  api.assertTestProject();

  const customerToken = await api.signIn(api.need('E2E_CUSTOMER_EMAIL'), api.need('E2E_CUSTOMER_PASSWORD'));
  const adminToken = await api.signIn(api.need('E2E_ADMIN_EMAIL'), api.need('E2E_ADMIN_PASSWORD'));
  const addressId = await api.defaultAddressId(customerToken);

  const raw = await settingsValues(KEYS, adminToken);
  // a multi-vendor cart only exists while the flag is on. It is settings data,
  // not code: turned on for this leg through the admin's own door, and put back
  // at the end of the run.
  const flagWasOn = raw.multi_vendor_cart_enabled === true;
  if (!flagWasOn) await setSetting('multi_vendor_cart_enabled', true, adminToken);
  const settings: FeeSettings = {
    mode: String(raw.delivery_fee_mode),
    base: Number(raw.base_delivery_fee),
    rate: Number(raw.per_km_rate),
    factor: Number(raw.distance_factor),
    pct: Number(raw.extra_vendor_fee_pct),
    formula: String(raw.fee_formula),
    gapKm: Number(raw.vendor_gap_km),
    rounding: String(raw.delivery_fee_rounding),
    rangeKm: raw.delivery_range_km === null ? null : Number(raw.delivery_range_km),
    outRate: Number(raw.out_of_range_per_km_rate ?? raw.per_km_rate),
    outRule: String(raw.out_of_range_rule),
  };
  const commissionPct = Number(raw.commission_pct);
  const maxVendors = Number(raw.max_vendors_per_cart);
  const otherFormula = settings.formula === 'compounding' ? 'additive' : 'compounding';

  // three vendors: the smallest cart in which the two formulas disagree, and
  // never more than the cart setting allows
  const vendorCount = Math.min(3, maxVendors);
  expect(vendorCount, 'the cart setting allows the three vendors this leg needs').toBeGreaterThanOrEqual(3);
  const kitchens = await api.fixtureKitchens(vendorCount);
  const lines = kitchens.map((kitchen) => ({ variant_id: kitchen.variantId, quantity: 1 }));

  let quoteOne: api.Quote;
  let quoteMany: api.Quote;
  let orderId = '';
  let order: api.OrderRow;

  await test.step('API: the cart quotes one vendor and three vendors', async () => {
    quoteOne = await api.quoteCart(customerToken, addressId, [lines[0]]);
    quoteMany = await api.quoteCart(customerToken, addressId, lines);
    expect(quoteMany.vendor_count, 'the quote counts the vendors in the cart').toBe(vendorCount);
    expect(quoteMany.mode, 'the quote says which fee mode priced it').toBe(settings.mode);
  });

  await test.step(`API: the fee is the formula, worked out from the settings (${settings.formula})`, async () => {
    expect(quoteOne.delivery_fee, 'one vendor pays the first-vendor fee').toBe(expectedDeliveryFee(quoteOne.legs, settings));
    expect(quoteMany.delivery_fee, `three vendors, ${settings.formula}`).toBe(expectedDeliveryFee(quoteMany.legs, settings));
    expect(quoteMany.delivery_fee, 'each added vendor costs extra, so three is not one').toBeGreaterThan(quoteOne.delivery_fee);
  });

  await test.step('API: the two formulas give different money here, so the switch below can be seen', async () => {
    const additive = expectedDeliveryFee(quoteMany.legs, settings, 'additive');
    const compounding = expectedDeliveryFee(quoteMany.legs, settings, 'compounding');
    expect(additive, 'additive and compounding agree on this cart, so this leg would prove nothing')
      .not.toBe(compounding);
  });

  const context = await browser.newContext();
  const page = await context.newPage();
  const commissionCard = () => page.locator('section[aria-labelledby="settings-commission"]');
  const formulaGroup = () => commissionCard().getByRole('group', { name: t('admin.settings.s.fee_formula.label') });

  await test.step('UI: the admin signs in and opens the commission settings', async () => {
    await signInThroughTheForm(page, api.need('E2E_ADMIN_EMAIL'), api.need('E2E_ADMIN_PASSWORD'));
    await page.goto('/admin/settings/?lang=en');
    await page.locator('#settings-tab-commission').click();
    await expect(formulaGroup()).toBeVisible();
  });

  await test.step(`UI: the admin switches the fee formula to ${otherFormula} and saves`, async () => {
    await formulaGroup().getByRole('button', { pressed: false }).click();
    await commissionCard().getByRole('button', { name: t('admin.settings.save') }).click();
    await expect(commissionCard().getByRole('status')).toContainText(t('admin.settings.saved'));
  });

  await test.step(`API: the cart is now priced with ${otherFormula}, and it is the other number`, async () => {
    const switched = await api.quoteCart(customerToken, addressId, lines);
    expect(switched.delivery_fee, `three vendors under ${otherFormula}`)
      .toBe(expectedDeliveryFee(switched.legs, settings, otherFormula));
  });

  await test.step('UI: the admin puts the formula back', async () => {
    await page.reload();
    await page.locator('#settings-tab-commission').click();
    await formulaGroup().getByRole('button', { pressed: false }).click();
    await commissionCard().getByRole('button', { name: t('admin.settings.save') }).click();
    await expect(commissionCard().getByRole('status')).toContainText(t('admin.settings.saved'));
  });

  await test.step('API: the cart is priced the original way again, and the order charges that fee', async () => {
    quoteMany = await api.quoteCart(customerToken, addressId, lines);
    expect(quoteMany.delivery_fee, `back to ${settings.formula}`).toBe(expectedDeliveryFee(quoteMany.legs, settings));
    orderId = await api.placeOrderWithLines(customerToken, addressId, lines);
    order = await api.readOrder(orderId, customerToken);
    expect(order.order_parts.length, 'one part per vendor').toBe(vendorCount);
    expect(order.items_total, 'the items total the cart showed').toBe(quoteMany.items_total);
    expect(order.delivery_fee_total, 'THE CART SHOWED THIS FEE AND THE SERVER CHARGED IT').toBe(quoteMany.delivery_fee);
    expect(order.total_payable, 'the total the cart showed is the total charged').toBe(quoteMany.total);
  });

  await test.step('API: each kitchen accepts its part and marks it ready', async () => {
    await api.vendorWalk(order.order_parts.map((part) => part.id));
  });

  await test.step('API: the rider delivers every part, so the order is delivered', async () => {
    await api.riderWalk(order.order_parts.map((part) => part.id), orderId, adminToken);
    const after = await api.readOrder(orderId, customerToken);
    expect(after.derived_status, 'the whole order reads delivered').toBe('delivered');
  });

  await test.step('API: the ledger takes the commission from the fee and pays each vendor its food', async () => {
    const rows = await ledgerRowsForOrder(orderId, adminToken);
    const fee = Number(order.delivery_fee_total);
    const commission = commissionOf(fee, commissionPct);
    const platform = rows.filter((row) => row.entry_type === 'platform_fee');
    expect(platform.length, 'one commission entry for the delivery').toBe(1);
    expect(platform[0].amount, `the platform keeps ${commissionPct}% of the delivery fee`).toBe(commission);

    for (const part of order.order_parts) {
      const due = rows.find((row) => row.entry_type === 'vendor_food_due' && row.account_id === part.vendor_id);
      expect(due?.amount, 'the vendor is owed its food total, not the fee')
        .toBe(Number(part.items_total) - Number(part.vendor_discount ?? 0));
    }

    const earning = rows.find((row) => row.entry_type === 'rider_earning');
    // one row per part, and the delivery fee rides on the first of them
    const cash = rows.filter((row) => row.entry_type === 'cash_collected')
      .reduce((sum, row) => sum + Number(row.amount), 0);
    expect(earning?.amount, 'the rider earns the fee minus the commission').toBe(-(fee - commission));
    expect(cash, 'the rider collected the total the customer paid').toBe(Number(order.total_payable));
  });

  await context.close();
  if (!flagWasOn) await setSetting('multi_vendor_cart_enabled', false, adminToken);
});
