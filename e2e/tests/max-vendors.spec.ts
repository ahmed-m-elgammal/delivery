// The cart's vendor limit: how many kitchens one cart may hold.
//
// The number is a setting, so nothing here is a number of vendors written down
// in the test. The value comes from the settings row, and the allowed choices
// come from the buttons the admin screen itself offers. The legs are API for the
// cart (the customer app has no browser build here) and UI for the change, made
// where a person makes it.
import { test, expect } from '@playwright/test';
import { t } from '../lib/strings';
import * as api from '../lib/api';
import { setSetting, settingsValues } from '../lib/settings';
import { signInThroughTheForm } from '../lib/session';

const KEYS = ['max_vendors_per_cart', 'multi_vendor_cart_enabled'];
const REFUSAL = 'place_order:too_many_vendors';

test.describe.configure({ mode: 'serial' });

test('the cart takes the number of vendors the setting allows, and refuses the next one', async ({ browser }) => {
  api.assertTestProject();

  const customerToken = await api.signIn(api.need('E2E_CUSTOMER_EMAIL'), api.need('E2E_CUSTOMER_PASSWORD'));
  const adminToken = await api.signIn(api.need('E2E_ADMIN_EMAIL'), api.need('E2E_ADMIN_PASSWORD'));
  const addressId = await api.defaultAddressId(customerToken);

  const raw = await settingsValues(KEYS, adminToken);
  const limit = Number(raw.max_vendors_per_cart);
  const flagWasOn = raw.multi_vendor_cart_enabled === true;
  if (!flagWasOn) await setSetting('multi_vendor_cart_enabled', true, adminToken);

  // every fixture kitchen, so a cart can always be one longer than the limit
  const kitchens = await api.fixtureKitchens(6);
  const linesFor = (count: number) => kitchens.slice(0, count).map((kitchen) => ({
    variant_id: kitchen.variantId,
    quantity: 1,
  }));

  /** place_order and give back what the server said, so a refusal can be read. */
  const tryOrder = async (count: number): Promise<{ orderId: string | null; error: string }> => {
    try {
      return { orderId: await api.placeOrderWithLines(customerToken, addressId, linesFor(count)), error: '' };
    } catch (failure) {
      return { orderId: null, error: String((failure as Error).message) };
    }
  };

  await test.step(`API: ${limit} vendors is the limit the setting holds, and it is enough for this cart`, async () => {
    expect(Number.isFinite(limit), 'the project has a max_vendors_per_cart value').toBe(true);
    const accepted = await tryOrder(limit);
    expect(accepted.error, `a cart of ${limit} vendors is accepted at the current limit`).toBe('');
    expect(accepted.orderId, 'the accepted cart became an order').not.toBeNull();
  });

  await test.step(`API: one vendor more than ${limit} is refused by the server`, async () => {
    const refused = await tryOrder(limit + 1);
    expect(refused.orderId, 'the cart past the limit is not placed').toBeNull();
    expect(refused.error, 'the server names the vendor limit as the reason').toContain(REFUSAL);
  });

  const context = await browser.newContext();
  const page = await context.newPage();
  const commissionCard = () => page.locator('section[aria-labelledby="settings-commission"]');
  const limitGroup = () => commissionCard()
    .getByRole('group', { name: t('admin.settings.s.max_vendors_per_cart.label') });

  await test.step('UI: the admin signs in and opens the commission settings', async () => {
    await signInThroughTheForm(page, api.need('E2E_ADMIN_EMAIL'), api.need('E2E_ADMIN_PASSWORD'));
    await page.goto('/admin/settings/?lang=en');
    await page.locator('#settings-tab-commission').click();
    await expect(limitGroup()).toBeVisible();
  });

  let changed = limit;
  await test.step('UI: the admin moves the limit to the other number the screen offers', async () => {
    // the choices come from the screen, so this file never names one
    const other = limitGroup().getByRole('button', { pressed: false });
    await expect(other).toHaveCount(1);
    await other.click();
    await commissionCard().getByRole('button', { name: t('admin.settings.save') }).click();
    await expect(commissionCard().getByRole('status')).toContainText(t('admin.settings.saved'));
    changed = Number((await settingsValues(KEYS, adminToken)).max_vendors_per_cart);
    expect(changed, 'the server took the number the screen sent, and it is a different one').not.toBe(limit);
  });

  await test.step(`API: the cart now takes ${changed} vendors and refuses the next`, async () => {
    const accepted = await tryOrder(changed);
    expect(accepted.error, `a cart of ${changed} vendors is accepted at the new limit`).toBe('');
    const refused = await tryOrder(changed + 1);
    expect(refused.orderId, 'the cart past the new limit is not placed').toBeNull();
    expect(refused.error, 'the same server refusal, at the new number').toContain(REFUSAL);
  });

  await test.step('UI: the admin puts the limit back', async () => {
    await page.reload();
    await page.locator('#settings-tab-commission').click();
    await limitGroup().getByRole('button', { pressed: false }).click();
    await commissionCard().getByRole('button', { name: t('admin.settings.save') }).click();
    await expect(commissionCard().getByRole('status')).toContainText(t('admin.settings.saved'));
    expect(Number((await settingsValues(KEYS, adminToken)).max_vendors_per_cart)).toBe(limit);
  });

  await context.close();
  if (!flagWasOn) await setSetting('multi_vendor_cart_enabled', false, adminToken);
});
