// Admin invite, end to end, against the deployed dashboard and the Supabase
// test project it is built for.
//
// What it proves, in order, with the seeded cycle accounts only:
//   1. a non-admin calling the invite function is refused before anything is
//      created (the caller check, from the outside);
//   2. an admin signs in on the deployed site and the admins screen opens;
//   3. the write path, with no email in it: an account that already exists and
//      has signed in is granted the role from the screen's second step, and the
//      role row and an admin-only call prove it;
//   4. a fresh address is invited (the mail path). The project sends on
//      Supabase's built-in mailer, which allows a couple of messages an hour and
//      refuses addresses that are not on the project team, so a refusal there is
//      reported as SKIP with the reason, never as a product failure.
//
// Test-only step, and it says so out loud: it sets a password on the accounts it
// makes with the service key, because nobody can read an invite email here. That
// is how tools/seed_cycle_test.sh makes its own logins. It runs on the test
// project only, and the script refuses any other project.
//
// Nothing is printed that carries a key, a token or a password.
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { chromium, type Page } from 'playwright';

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
const functionUrl = `${url}/functions/v1/invite-admin`;

// The seed refuses to run anywhere but the test project, and so does this: the
// step below sets a password, which is a write to a real login.
if (!url.startsWith(`https://${ref}.`)) {
  throw new Error('refusing to run: SUPABASE_URL does not belong to SUPABASE_PROJECT_REF');
}
if (process.env.CYCLE_TEST_OK !== 'yes') {
  throw new Error('refusing to run: set CYCLE_TEST_OK=yes, and only for the test project');
}

let failures = 0;
let skips = 0;
function report(step: string, ok: boolean, observed: string) {
  if (!ok) failures += 1;
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${observed}`);
}
function skip(step: string, reason: string) {
  skips += 1;
  console.log(`SKIP | ${step} | ${reason}`);
}

const fresh = (): SupabaseClient =>
  createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });

const err = (e: { code?: string; message?: string } | null) =>
  e ? `${e.code ?? '?'} ${e.message ?? ''}`.trim() : 'none';

async function signIn(email: string, password: string): Promise<SupabaseClient> {
  const client = fresh();
  const { error } = await client.auth.signInWithPassword({ email, password });
  if (error) throw new Error(`sign-in failed for the seeded account (${error.code ?? error.status})`);
  return client;
}

/** The service key, fetched with the access token for this run only. Never printed. */
async function serviceKey(): Promise<string> {
  const res = await fetch(`https://api.supabase.com/v1/projects/${ref}/api-keys?reveal=true`, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (!res.ok) throw new Error(`could not read the service key (${res.status})`);
  const rows = (await res.json()) as { name?: string; api_key?: string }[];
  const found = rows.find((row) => row.name === 'service_role')?.api_key ?? '';
  if (found === '') throw new Error('could not read the service key');
  console.log('::add-mask::' + found);
  return found;
}

const adminEmail = need('CYCLE_ADMIN_EMAIL');
const adminPassword = need('CYCLE_ADMIN_PASSWORD');
const vendorEmail = need('CYCLE_VENDOR_EMAIL');
const vendorPassword = need('CYCLE_VENDOR_PASSWORD');
const stamp = Date.now().toString(36);

// 1. the caller check, from the outside --------------------------------------
const vendor = await signIn(vendorEmail, vendorPassword);
const vendorJwt = (await vendor.auth.getSession()).data.session?.access_token ?? '';

const refused = await fetch(functionUrl, {
  method: 'POST',
  headers: { apikey: key, Authorization: `Bearer ${vendorJwt}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email: `nobody-${stamp}@marketak.test` }),
});
const refusedBody = (await refused.json().catch(() => ({}))) as { error?: string };
report(
  'a vendor who is not an admin is refused by the deployed function',
  refused.status === 403,
  `status ${refused.status}, body ${JSON.stringify(refusedBody)}`,
);

const anon = await fetch(functionUrl, {
  method: 'POST',
  headers: { apikey: key, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email: `nobody-${stamp}@marketak.test` }),
});
report('a call with no session is refused', anon.status === 401, `status ${anon.status}`);

// 2. the admin signs in on the deployed site ---------------------------------
const admin = await signIn(adminEmail, adminPassword);
const browser = await chromium.launch();
const page: Page = await browser.newPage({ viewport: { width: 1280, height: 1000 } });
const bodyText = async () => (await page.locator('body').innerText()).replace(/\s+/g, ' ');

await page.goto(`${site}/login/?lang=en`, { waitUntil: 'networkidle' });
await page.locator('input[autocomplete="username"]').fill(adminEmail);
await page.locator('input[autocomplete="current-password"]').fill(adminPassword);
await page.locator('button[type="submit"]').click();
await page.waitForURL((u) => !u.pathname.startsWith('/login'), { timeout: 20000 }).catch(() => undefined);
report('the seeded admin signs in on the deployed site', !page.url().includes('/login'), page.url());

await page.goto(`${site}/admin/admins/?lang=en`, { waitUntil: 'networkidle' });
report('the admins screen opens for an admin', (await bodyText()).includes('Who is an admin'), page.url());
await page.screenshot({ path: 'smoke-admin-admins.png', fullPage: true });

// 3. the write path, with no email in it ------------------------------------
// an account that exists and has signed in once, so the second step can grant it
const service = await serviceKey();
const targetEmail = `grant-target-${stamp}@marketak.test`;
const targetPassword = `inv${stamp}Aa1`;
const created = await fetch(`${url}/auth/v1/admin/users`, {
  method: 'POST',
  headers: { apikey: service, Authorization: `Bearer ${service}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email: targetEmail, password: targetPassword, email_confirm: true }),
});
const createdBody = (await created.json().catch(() => ({}))) as { id?: string };
report('an existing account for the no-mailer case', created.ok && Boolean(createdBody.id), `status ${created.status}`);
// sign in once: the dialog refuses a login nobody has ever used, on purpose
await signIn(targetEmail, targetPassword);

await page.goto(`${site}/admin/admins/?lang=en`, { waitUntil: 'networkidle' });
await page.fill('input[name="email"]', targetEmail);
await page.locator('form#admin-invite-panel button[type="submit"]').click();
await page.waitForTimeout(2000);
const asked = await bodyText();
await page.screenshot({ path: 'smoke-admin-confirm.png', fullPage: true });
report(
  'the screen asks before it promotes an account that already exists',
  asked.includes('already has a login') && asked.includes(targetEmail),
  asked.slice(0, 200),
);

await page.locator('form#admin-invite-panel button[type="button"]').first().click();
await page.waitForTimeout(2000);
const confirmed = await bodyText();
await page.screenshot({ path: 'smoke-admin-granted.png', fullPage: true });
report(
  'the confirmed grant lands from the screen',
  /role is on/i.test(confirmed),
  confirmed.slice(0, 200),
);

const list = await admin.rpc('admin_admins_list');
const rows = (list.data ?? []) as { email?: string; status?: string; user_id?: string }[];
const row = rows.find((entry) => (entry.email ?? '').toLowerCase() === targetEmail.toLowerCase());
report(
  'the role row lands',
  row?.status === 'approved',
  `error ${err(list.error)}, row ${JSON.stringify(row ?? null)}`,
);

const granted = await signIn(targetEmail, targetPassword);
const invitedList = await granted.rpc('admin_admins_list');
report(
  'the new admin passes an admin-only call',
  !invitedList.error && Array.isArray(invitedList.data),
  `error ${err(invitedList.error)}`,
);

// 4. the mail path, which the project's own mailer can refuse ----------------
const invitee = `invite-${stamp}@marketak.test`;
const adminJwt = (await admin.auth.getSession()).data.session?.access_token ?? '';
const sent = await fetch(functionUrl, {
  method: 'POST',
  headers: { apikey: key, Authorization: `Bearer ${adminJwt}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email: invitee }),
});
const sentBody = (await sent.json().catch(() => ({}))) as { error?: string; invited?: boolean };
if (sent.ok) {
  report('a fresh address is invited', sentBody.invited === true, `status ${sent.status}`);
} else if (sent.status === 429 || sentBody.error === 'invite_rate_limited') {
  skip('a fresh address is invited', "the project's built-in mailer allows a couple of messages an hour");
} else if (sent.status === 422 || sentBody.error === 'invite_address_not_authorized') {
  skip('a fresh address is invited', "the project's built-in mailer only delivers to team addresses");
} else {
  report('a fresh address is invited', false, `status ${sent.status}, body ${JSON.stringify(sentBody)}`);
}

await browser.close();

console.log(failures === 0 ? `ALL PASS (${skips} skipped)` : `${failures} FAILED (${skips} skipped)`);
if (failures > 0) process.exit(1);
