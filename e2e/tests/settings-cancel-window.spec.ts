// One setting, changed where a person changes it, checked where it has to show
// up. The admin settings screen is driven in the browser; the behaviour it
// controls is read back at the API layer, because the customer app has no
// browser build here and this suite will not pretend it has one.
//
// The suite puts the value back the way it found it, so a run leaves the test
// project as it arrived.
import { test, expect } from '@playwright/test';
import { t } from '../lib/strings';
import * as api from '../lib/api';
import { setSetting, settingValue } from '../lib/settings';
import { signInThroughTheForm } from '../lib/session';

const SLUG = process.env.E2E_VENDOR_SLUG ?? 'demo-marketak-kitchen';
const KEY = 'cancel_window_min';
/** The value the project held when the run started, so afterAll can put it back. */
let originalValue: number | null = null;

test.describe.configure({ mode: 'serial' });

test('a cancel window changed in the admin screen is the window the server enforces, and back', async ({ browser }) => {
  api.assertTestProject();

  const customerToken = await api.signIn(api.need('E2E_CUSTOMER_EMAIL'), api.need('E2E_CUSTOMER_PASSWORD'));
  const addressId = await api.defaultAddressId(customerToken);
  const vendor = await api.vendorFixture(SLUG);

  const original = Number(await settingValue(KEY));
  originalValue = original;
  const changed = original === 9 ? 11 : 9;
  expect(Number.isFinite(original), `the project has a ${KEY} value to work with`).toBe(true);

  const context = await browser.newContext();
  const page = await context.newPage();
  const field = () => page.getByLabel(t('admin.settings.s.cancel_window_min.label'));
  const ordersCard = () => page.locator('section[aria-labelledby="settings-orders"]');
  const openOrdersTab = async () => {
    await page.locator('#settings-tab-orders').click();
    await expect(field()).toBeVisible();
  };
  const save = async (value: number) => {
    await field().fill(String(value));
    await ordersCard().getByRole('button', { name: t('admin.settings.save') }).click();
    await expect(ordersCard().getByRole('status')).toContainText(t('admin.settings.saved'));
  };

  await test.step('UI: the admin signs in through the login screen', async () => {
    await signInThroughTheForm(page, api.need('E2E_ADMIN_EMAIL'), api.need('E2E_ADMIN_PASSWORD'));
    await expect(page).toHaveURL(/\/admin\//);
  });

  await test.step('UI: the order deadlines tab shows the value the project holds', async () => {
    await page.goto('/admin/settings/?lang=en');
    await openOrdersTab();
    await expect(field()).toHaveValue(String(original));
  });

  await test.step('UI: the admin changes the cancel window and saves it', async () => {
    await save(changed);
  });

  await test.step('UI: the screen reads the new value back after a reload', async () => {
    await page.reload();
    await openOrdersTab();
    await expect(field()).toHaveValue(String(changed));
  });

  await test.step('API: the value the screen saved is the value the server holds', async () => {
    expect(Number(await settingValue(KEY))).toBe(changed);
  });

  await test.step('API: an order placed after the change carries the new cancel window', async () => {
    const orderId = await api.placeOrder(customerToken, addressId, vendor.variantId, 1);
    const order = await api.readOrder(orderId, customerToken);
    const part = order.order_parts[0];
    expect(part.cancellable_until, 'a placed part has a cancel deadline').not.toBeNull();
    const windowMinutes = Math.round(
      (Date.parse(part.cancellable_until as string) - Date.parse(order.placed_at)) / 60_000,
    );
    expect(windowMinutes, 'the cancel window the customer is given').toBe(changed);
    const cancelled = await api.rpc('cancel_order', { p_order_id: orderId, p_reason: null }, customerToken);
    expect(cancelled.status, `cancel_order answered ${cancelled.status}`).toBeLessThan(300);
  });

  await test.step('UI: the admin puts the old value back', async () => {
    await page.reload();
    await openOrdersTab();
    await save(original);
  });

  await test.step('API: the server is back to the value it started with', async () => {
    expect(Number(await settingValue(KEY))).toBe(original);
    const orderId = await api.placeOrder(customerToken, addressId, vendor.variantId, 1);
    const order = await api.readOrder(orderId, customerToken);
    const part = order.order_parts[0];
    const windowMinutes = Math.round(
      (Date.parse(part.cancellable_until as string) - Date.parse(order.placed_at)) / 60_000,
    );
    expect(windowMinutes, 'the window is the original one again').toBe(original);
    await api.rpc('cancel_order', { p_order_id: orderId, p_reason: null }, customerToken);
  });

  await context.close();
});

// A run that dies between the change and the restore would leave the test
// project with the wrong cancel window, and the next run would start from it.
// This puts the value back through the same server door the screen uses, and
// it runs whether the test passed or failed.
test.afterAll(async () => {
  const adminToken = await api.signIn(api.need('E2E_ADMIN_EMAIL'), api.need('E2E_ADMIN_PASSWORD'));
  if (originalValue === null) return;
  const now = Number(await settingValue(KEY));
  if (now !== originalValue) await setSetting(KEY, originalValue, adminToken);
});
