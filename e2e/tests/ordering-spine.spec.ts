// The spine, in the shape this repo can actually drive:
//
//   API   the customer places the order (the app's own RPC path; the customer
//         app has no browser build here, so this leg is API and is named so)
//   UI    the vendor board shows it, the vendor accepts it, the vendor marks it
//         ready: the real screen, real clicks, in a real browser
//   API   the rider claims it, picks it up, drives it and delivers it (the
//         rider app has no browser build here either)
//   UI    the admin orders screen finds the order, and the admin settlements
//         screen shows the money the ledger holds
//
// No step here is called app coverage. The UI steps are dashboard coverage.
import { test, expect } from '@playwright/test';
import { t, piastersFromText } from '../lib/strings';
import * as api from '../lib/api';
import { ledgerBalance, ledgerRowsForOrder } from '../lib/ledger';
import { chooseStoreIfAsked, signInThroughTheForm } from '../lib/session';

const SLUG = process.env.E2E_VENDOR_SLUG ?? 'demo-marketak-kitchen';

test.describe.configure({ mode: 'serial' });

test('the order travels from the customer to the vendor board, to the rider, to the admin money screen', async ({ browser }) => {
  api.assertTestProject();

  const customerToken = await api.signIn(api.need('E2E_CUSTOMER_EMAIL'), api.need('E2E_CUSTOMER_PASSWORD'));
  const adminToken = await api.signIn(api.need('E2E_ADMIN_EMAIL'), api.need('E2E_ADMIN_PASSWORD'));
  const vendor = await api.vendorFixture(SLUG);
  const addressId = await api.defaultAddressId(customerToken);

  let orderId = '';
  let code = '';
  let order: api.OrderRow | null = null;

  await test.step('API: the customer places a cash delivery order (place_order)', async () => {
    orderId = await api.placeOrder(customerToken, addressId, vendor.variantId, 2);
    order = await api.readOrder(orderId, customerToken);
    code = await api.adminOrderCode(orderId, adminToken);
    expect(order.payment_method, 'cash on delivery').toBe('cash');
    expect(order.order_parts[0].status_code, 'a new part waits for the vendor').toBe('placed');
  });

  const partId = order!.order_parts[0].id;
  const vendorContext = await browser.newContext();
  const vendorPage = await vendorContext.newPage();

  await test.step('UI: the vendor signs in on the login screen', async () => {
    await signInThroughTheForm(vendorPage, api.need('E2E_VENDOR_EMAIL'), api.need('E2E_VENDOR_PASSWORD'));
    // the vendor home exactly, not "any address ending in a slash": /admin/ ends
    // in one too, and a login that also holds an admin row lands there
    await expect(vendorPage, 'a vendor lands on the live board').toHaveURL((url) => url.pathname === '/');
    // the login is staff at several kitchens, so the board asks which store it is
    // for: the one this order was placed with
    await chooseStoreIfAsked(vendorPage, vendor.nameEn);
  });

  const card = vendorPage.locator(`#order-${partId}`);

  await test.step('UI: the order the customer just placed is on the live board', async () => {
    await vendorPage.goto('/?lang=en');
    if (!(await card.isVisible().catch(() => false))) await vendorPage.reload();
    await expect(card, `the board shows order ${code}`).toBeVisible();
    await expect(card).toContainText(`#${code}`);
  });

  await test.step('UI: the vendor accepts it, and the card offers the next step', async () => {
    await card.getByRole('button', { name: t('order.accept') }).click();
    await expect(card.getByRole('button', { name: t('order.markReady') })).toBeVisible();
  });

  await test.step('API: the accept reached the server', async () => {
    const after = await api.readOrder(orderId, customerToken);
    expect(after.order_parts[0].status_code, 'the vendor acceptance is the part status').toBe('preparing');
  });

  await test.step('UI: the vendor marks it ready', async () => {
    await card.getByRole('button', { name: t('order.markReady') }).click();
    await expect(card).toContainText(t('order.readyChip'));
  });

  await test.step('API: the part is ready on the server', async () => {
    const after = await api.readOrder(orderId, customerToken);
    expect(after.order_parts[0].status_code).toBe('ready');
  });

  await test.step('API: the rider takes it, drives it and delivers it', async () => {
    await api.riderWalk([partId], orderId, adminToken);
    const after = await api.readOrder(orderId, customerToken);
    expect(after.derived_status, 'the whole order reads delivered').toBe('delivered');
  });

  const adminContext = await browser.newContext();
  const adminPage = await adminContext.newPage();

  await test.step('UI: the admin signs in and lands on the admin home', async () => {
    await signInThroughTheForm(adminPage, api.need('E2E_ADMIN_EMAIL'), api.need('E2E_ADMIN_PASSWORD'));
    await expect(adminPage).toHaveURL(/\/admin\//);
  });

  await test.step('UI: the admin orders screen finds the order by its code', async () => {
    await adminPage.goto('/admin/orders/?lang=en');
    await adminPage.getByPlaceholder(t('admin.ordersearch.queryHint')).fill(code);
    await expect(adminPage.getByText(code, { exact: true })).toBeVisible();
  });

  await test.step('UI: the admin settlements screen shows the balance the ledger holds', async () => {
    const riderToken = await api.signIn(api.need('E2E_RIDER_EMAIL'), api.need('E2E_RIDER_PASSWORD'));
    const riderId = await api.userIdOf(riderToken);
    const vendorBalance = await ledgerBalance('vendor', vendor.id, adminToken);
    const riderBalance = await ledgerBalance('rider', riderId, adminToken);
    const riderName = await api.displayName(riderId, adminToken);

    await adminPage.goto('/admin/settlements/?lang=en');
    await adminPage.getByRole('tab', { name: t('admin.settlements.tab.vendor') }).click();
    const vendorRow = adminPage.locator('li').filter({ hasText: vendor.nameEn }).first();
    await expect(vendorRow, `the settlements screen lists ${vendor.nameEn}`).toBeVisible();
    expect(piastersFromText(await vendorRow.innerText()), 'the vendor balance on screen is the ledger sum')
      .toBe(vendorBalance);

    await adminPage.getByRole('tab', { name: t('admin.settlements.tab.rider') }).click();
    const riderRow = adminPage.locator('li').filter({ hasText: riderName }).first();
    await expect(riderRow, `the settlements screen lists ${riderName}`).toBeVisible();
    expect(piastersFromText(await riderRow.innerText()), 'the cash with the rider on screen is the ledger sum')
      .toBe(riderBalance);
  });

  await test.step('API: the ledger wrote this order\'s vendor food money and rider cash', async () => {
    const rows = await ledgerRowsForOrder(orderId, adminToken);
    const part = order!.order_parts[0];
    const vendorDue = rows.find((row) => row.entry_type === 'vendor_food_due');
    const cashCollected = rows.find((row) => row.entry_type === 'cash_collected');
    expect(vendorDue?.amount, 'the vendor is owed the food total').toBe(part.items_total - part.vendor_discount);
    expect(cashCollected?.amount, 'the rider collected the total the customer paid').toBe(order!.total_payable);
  });

  await vendorContext.close();
  await adminContext.close();
});
