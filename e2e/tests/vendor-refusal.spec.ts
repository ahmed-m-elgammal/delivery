// The vendor refuses an order, on the board where a vendor does it.
//
// UI leg: the vendor signs in and presses Reject on the order's card, and the
// order leaves the board. API legs: the part is closed as rejected, the order
// reads cancelled, and nobody is charged for it - no delivery fee, no
// commission, no food owed, no cash to collect. A refusal is the vendor saying
// it cannot make the order, so the money must not move at all; if a future
// change ever ledgers a rejected part, this is the test that says so.
//
// The other half of the old item 4 (an item the vendor marks unavailable, then
// cancelled after a wait) is not covered anywhere, because the product does not
// implement it: order_items.is_unavailable is never written and the
// unavailable_item_cancel_min setting has no reader. There is nothing to drive.
import { test, expect } from '@playwright/test';
import { t } from '../lib/strings';
import * as api from '../lib/api';
import { ledgerRowsForOrder } from '../lib/ledger';
import { chooseStoreIfAsked, signInThroughTheForm } from '../lib/session';

// the kitchen the vendor board is showing: the same one the spine spec drives,
// because the board opens on that branch and a fixture kitchen would need the
// branch switched first
const SLUG = process.env.E2E_VENDOR_SLUG ?? 'demo-marketak-kitchen';

test.describe.configure({ mode: 'serial' });

test('the vendor refuses the order on its board, and no money moves for it', async ({ browser }) => {
  api.assertTestProject();

  const customerToken = await api.signIn(api.need('E2E_CUSTOMER_EMAIL'), api.need('E2E_CUSTOMER_PASSWORD'));
  const adminToken = await api.signIn(api.need('E2E_ADMIN_EMAIL'), api.need('E2E_ADMIN_PASSWORD'));
  const addressId = await api.defaultAddressId(customerToken);
  const kitchen = await api.vendorFixture(SLUG);

  let orderId = '';
  let order: api.OrderRow;
  let partId = '';

  await test.step('API: the customer places an order the kitchen has not answered', async () => {
    orderId = await api.placeOrder(customerToken, addressId, kitchen.variantId);
    order = await api.readOrder(orderId, customerToken);
    expect(order.order_parts.length, 'one kitchen, one part').toBe(1);
    partId = order.order_parts[0].id;
    expect(order.order_parts[0].status_code, 'the part starts where the kitchen can still refuse it').toBe('placed');
    expect(Number(order.total_payable), 'the order carries a total the customer would pay').toBeGreaterThan(0);
  });

  const context = await browser.newContext();
  const page = await context.newPage();
  const card = () => page.locator(`#order-${partId}`);

  await test.step('UI: the vendor refuses it on the board', async () => {
    await signInThroughTheForm(page, api.need('E2E_VENDOR_EMAIL'), api.need('E2E_VENDOR_PASSWORD'));
    // the vendor home exactly: /admin/ ends in a slash as well, and a login that
    // also holds an admin row is sent there instead of the board
    await expect(page, 'a vendor lands on the live board').toHaveURL((url) => url.pathname === '/');
    // the login is staff at several kitchens: refuse on the one this order went to
    await chooseStoreIfAsked(page, kitchen.nameEn);
    await page.goto('/?lang=en');
    if (!(await card().isVisible().catch(() => false))) await page.reload();
    await expect(card(), 'the order is on the board to refuse').toBeVisible();
    await card().getByRole('button', { name: t('order.reject') }).click();
    await expect(card(), 'a refused order leaves the live board').toHaveCount(0);
  });

  await test.step('API: the part is rejected and the order is closed as cancelled', async () => {
    const after = await api.readOrder(orderId, customerToken);
    expect(after.order_parts[0].status_code, 'the server recorded the refusal').toBe('rejected');
    expect(after.derived_status, 'the order reads cancelled to the customer and the admin').toBe('cancelled');
  });

  await test.step('API: nobody is charged for an order the vendor refused', async () => {
    const rows = await ledgerRowsForOrder(orderId, adminToken);
    expect(rows, 'no fee, no commission, no food owed and no cash: the ledger stays empty')
      .toHaveLength(0);
  });

  await context.close();
});
