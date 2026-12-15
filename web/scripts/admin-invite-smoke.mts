// Admin invite, end to end, against the deployed dashboard and the Supabase
// test project it is built for.
//
// What it proves, in order, with the seeded cycle accounts only:
//   1. a non-admin calling the invite function is refused before anything is
//      created (the caller check, from the outside);
//   2. an admin signs in on the deployed site and invites a fresh address from
//      /admin/admins/ (the real screen, the real function);
//   3. the role row lands: admin_admins_list, read on the inviting admin's own
//      token, holds the new address as approved;
//   4. the invited person can sign in and pass an admin-only call, so the role
//      is real and not just a row.
//
// Test-only step, and it says so out loud: step 4 sets a password on the invited
// login with the service key, because nobody can read an invite email here. That
// is how tools/seed_cycle_test.sh makes its own logins. It runs on the test
// project only, and the workflow refuses any other project.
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
function report(step: string, ok: boolean, observed: string) {
  if (!ok) failures += 1;
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${observed}`);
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

// 1. the caller check, from the outside --------------------------------------
const vendor = await signIn(vendorEmail, vendorPassword);
const vendorJwt = (await vendor.auth.getSession()).data.session?.access_token ?? '';
const invitee = `invite-${Date.now().toString(36)}@marketak.test`;

const refused = await fetch(functionUrl, {
  method: 'POST',
  headers: { apikey: key, Authorization: `Bearer ${vendorJwt}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email: invitee }),
});
const refusedBody = (await refused.json().catch(() => ({}))) as {
  error?: string;
  cause?: string;
};
report(
  'a vendor who is not an admin is refused by the deployed function',
  refused.status === 403,
  // the whole body, because a 502 here is the one answer that needs a reason
  `status ${refused.status}, body ${JSON.stringify(refusedBody)}`,
);

const anon = await fetch(functionUrl, {
  method: 'POST',
  headers: { apikey: key, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email: invitee }),
});
report('a call with no session is refused', anon.status === 401, `status ${anon.status}`);

// 2. the admin invites from the real screen ----------------------------------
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
const navHasAdmins = (await bodyText()).includes('Who is an admin');
report('the admins screen opens for an admin', navHasAdmins, page.url());
await page.screenshot({ path: 'smoke-admin-admins.png', fullPage: true });

await page.fill('input[name="email"]', invitee);
await page.locator('form#admin-invite-panel button[type="submit"]').click();
await page.waitForTimeout(2500);
const afterInvite = await bodyText();
await page.screenshot({ path: 'smoke-admin-invited.png', fullPage: true });
report(
  'the invite lands from the screen',
  afterInvite.includes(invitee) && /role is on/i.test(afterInvite),
  afterInvite.slice(0, 160),
);

// 3. the role row, read on the inviting admin's own token --------------------
const list = await admin.rpc('admin_admins_list');
const rows = (list.data ?? []) as { email?: string; status?: string; user_id?: string }[];
const row = rows.find((entry) => (entry.email ?? '').toLowerCase() === invitee);
report('the role row lands', row?.status === 'approved', `error ${err(list.error)}, row ${JSON.stringify(row ?? null)}`);

// 4. the invited person signs in and passes an admin-only call ---------------
// test-only: nobody can read the invite email here, so the password is set the
// way the seed sets its own logins. Test project only, guarded above.
const service = await serviceKey();
const password = `inv${Date.now().toString(36)}Aa1`;
const setPassword = await fetch(`${url}/auth/v1/admin/users/${row?.user_id ?? ''}`, {
  method: 'PUT',
  headers: { apikey: service, Authorization: `Bearer ${service}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ password, email_confirm: true }),
});
report('the invited login can be given a password for this run', setPassword.ok, `status ${setPassword.status}`);

const invited = await signIn(invitee, password);
const invitedList = await invited.rpc('admin_admins_list');
report(
  'the invited admin passes an admin-only call',
  !invitedList.error && Array.isArray(invitedList.data),
  `error ${err(invitedList.error)}`,
);

await page.goto(`${site}/login/?lang=en`, { waitUntil: 'networkidle' });
await page.evaluate(() => window.localStorage.clear());
await page.goto(`${site}/login/?lang=en`, { waitUntil: 'networkidle' });
await page.locator('input[autocomplete="username"]').fill(invitee);
await page.locator('input[autocomplete="current-password"]').fill(password);
await page.locator('button[type="submit"]').click();
await page.waitForURL((u) => !u.pathname.startsWith('/login'), { timeout: 20000 }).catch(() => undefined);
await page.goto(`${site}/admin/admins/?lang=en`, { waitUntil: 'networkidle' });
const invitedScreen = await bodyText();
await page.screenshot({ path: 'smoke-invited-admin-signed-in.png', fullPage: true });
report(
  'the new admin opens the admins screen on the deployed dashboard',
  invitedScreen.includes('Who is an admin'),
  page.url(),
);

await browser.close();

console.log(failures === 0 ? 'ALL PASS' : `${failures} FAILED`);
if (failures > 0) process.exit(1);
