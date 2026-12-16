// Signing in the way a person does: the real login form on the real screen.
// The suite never mints a session by hand for a screen it drives.
import { expect, type Page } from '@playwright/test';
import { t } from './strings.ts';

export async function signInThroughTheForm(page: Page, email: string, password: string): Promise<void> {
  await page.goto('/login/?lang=en');
  // the two inputs by their autocomplete, the way the repo's role smoke finds
  // them: getByLabel('Password') also matches the show-password button
  await page.locator('input[autocomplete="username"]').fill(email);
  await page.locator('input[autocomplete="current-password"]').fill(password);
  await page.getByRole('button', { name: t('login.submit') }).click();
  await page.waitForURL((url) => !url.pathname.startsWith('/login'), { timeout: 45_000 });
}

/**
 * A login that is staff at more than one store is asked which store it is
 * working on before any screen renders. That is a real question the dashboard
 * asks, not a wall, so the suite answers it the way a person would: it picks the
 * store the test is about, by name.
 *
 * By name, never the first button. Which store sits first depends on what the
 * seed cleanup left behind, so clicking blind would make the spec pass or fail
 * on the order of a list, and a store that is missing fails here by name instead
 * of turning into a wait for a card that was never going to appear.
 *
 * The wait polls rather than waiting once on the question, because the chooser
 * renders only after the membership read comes back. That read is quick (three
 * hops, about 0.7s cold: auth, then the staff rows, then the stores and their
 * branches together), but it is asynchronous, so the question is never in the
 * first paint. A single-store login shows no chooser, and the loop leaves as soon
 * as the store button it wants is on screen.
 */
export async function chooseStoreIfAsked(page: Page, storeName: string): Promise<void> {
  const store = page.getByRole('button', { name: storeName, exact: true });
  const deadline = Date.now() + 60_000;
  let asked = false;
  while (Date.now() < deadline) {
    if (await store.isVisible().catch(() => false)) {
      asked = true;
      break;
    }
    await page.waitForTimeout(500);
  }
  if (!asked) return;
  await store.click();
  await expect(store, `the chooser gives way after picking ${storeName}`).toBeHidden();
}
