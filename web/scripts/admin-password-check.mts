// Sets a known password on the seeded test admin, then proves it works: an API
// sign-in, the admin-only read, and a real browser sign-in on the deployed
// dashboard. The password is generated here and written to a file for the
// workflow to upload; it is never printed.
//
// Test project only, and only the cycle-admin fixture account.
import { createClient } from '@supabase/supabase-js';
import { chromium } from 'playwright';
import { randomBytes } from 'node:crypto';
import { writeFileSync } from 'node:fs';

const need = (name: string): string => {
  const value = process.env[name];
  if (!value) throw new Error(`missing ${name}`);
  return value;
};

const url = need('SUPABASE_URL').replace(/\/$/, '');
const key = need('SUPABASE_PUBLISHABLE_KEY');
const ref = need('SUPABASE_PROJECT_REF');
const accessToken = need('SUPABASE_ACCESS_TOKEN');
const site = (process.env.SMOKE_SITE ?? 'https://marketak-dashboard.pages.dev').replace(/\/$/, '');
const email = 'cycle-admin@marketak.test';

if (!url.startsWith(`https://${ref}.`)) {
  throw new Error('refusing to run: SUPABASE_URL does not belong to SUPABASE_PROJECT_REF');
}

const apiRes = await fetch(`https://api.supabase.com/v1/projects/${ref}/api-keys?reveal=true`, {
  headers: { Authorization: `Bearer ${accessToken}` },
});
if (!apiRes.ok) throw new Error(`management API answered ${apiRes.status} for the api-keys read`);
const rows = (await apiRes.json()) as { name?: string; api_key?: string }[];
const service = rows.find((row) => row.name === 'service_role')?.api_key ?? '';
if (service === '') throw new Error('no service_role key in the management API answer');
console.log('::add-mask::' + service);

// a password with the shape Supabase accepts: letters, digits, a symbol, mixed case
const password = 'Kx' + randomBytes(15).toString('base64url') + '9!';

const listed = await fetch(`${url}/auth/v1/admin/users?per_page=200`, {
  headers: { apikey: service, Authorization: `Bearer ${service}` },
});
const users = ((await listed.json().catch(() => ({}))) as { users?: { id: string; email?: string }[] }).users ?? [];
const user = users.find((entry) => (entry.email ?? '').toLowerCase() === email);
if (!user) throw new Error(`${email} is not on this project`);

const put = await fetch(`${url}/auth/v1/admin/users/${user.id}`, {
  method: 'PUT',
  headers: { apikey: service, Authorization: `Bearer ${service}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ password, email_confirm: true }),
});
console.log(`set the password on ${email}: status ${put.status}`);

const client = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
const signed = await client.auth.signInWithPassword({ email, password });
console.log(`api sign-in with the new password: ${signed.error ? signed.error.message : 'ok'}`);
const rpc = await client.rpc('admin_admins_list');
console.log(`admin-only read as that login: ${rpc.error ? rpc.error.message : `an array of ${(rpc.data ?? []).length}`}`);

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1280, height: 1000 } });
await page.goto(`${site}/login/?lang=en`, { waitUntil: 'networkidle' });
await page.locator('input[autocomplete="username"]').fill(email);
await page.locator('input[autocomplete="current-password"]').fill(password);
await page.locator('button[type="submit"]').click();
await page.waitForURL((u) => !u.pathname.startsWith('/login'), { timeout: 25000 }).catch(() => undefined);
const landed = page.url();
console.log(`browser sign-in on the deployed dashboard: ${landed}`);
await page.goto(`${site}/admin/admins/?lang=en`, { waitUntil: 'networkidle' });
const text = (await page.locator('body').innerText()).replace(/\s+/g, ' ');
console.log(`admins screen as that login: ${text.includes('Who is an admin') ? 'opened' : 'did not open'}`);
await page.screenshot({ path: 'fixture-admin-signin.png', fullPage: true });
await browser.close();

if (signed.error || rpc.error || landed.includes('/login')) {
  throw new Error('the new password did not work; nothing to hand over');
}

writeFileSync('/tmp/fixture-admin-pw.txt', password + '\n');
console.log('the password is in the uploaded file, not in this log');
