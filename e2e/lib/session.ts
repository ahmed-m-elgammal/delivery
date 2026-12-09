// Signing in the way a person does: the real login form on the real screen.
// The suite never mints a session by hand for a screen it drives.
import type { Page } from '@playwright/test';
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
