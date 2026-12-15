// Admin invite, end to end, against the deployed dashboard and the Supabase
// test project it is built for.
//
// What it proves, in order:
//   1. a call with no session is refused (401);
//   2. an account this script makes itself, holding no role at all, is refused
//      by the deployed function (403). It makes its own, because the seeded test
//      accounts on this project already hold the admin role;
//   3. that same role-less account cannot read the admin list: the RPC's own
//      is_admin() gate answers 42501. This is the check that would catch a gate
//      that stopped firing;
//   4. an admin signs in on the deployed site and the admins screen opens;
//   5. the write path, with no email in it: an account that already exists and
//      has signed in is granted the role from the screen's second step, and the
//      role row and an admin-only call prove it;
//   6. a fresh address is invited (the mail path). The project sends on
//      Supabase's built-in mailer, which allows a couple of messages an hour and
//      refuses addresses that are not on the project team, so a refusal there is
//      reported as SKIP with the reason, never as a product failure.
//
// Test-only steps, and they say so: it makes logins with the service key and
// sets their passwords, because nobody can read an invite email here. That is
// how tools/seed_cycle_test.sh makes its own logins. It runs on the test project
// only, and the script refuses any other project.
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
  if (error) throw new Error(`sign-in failed for ${email} (${error.code ?? error.status})`);
  return client;
}

/** The service key, fetched with the access token for this run only. Never printed. */
async function serviceKey(): Promise<string> {
  const res = await fetch(`https://api.supabase.com/v1/projects/${ref}/api-keys?reveal=true`, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (!res.ok) {
    throw new Error(`could not read the service key from the management API (${res.status})`);
  }
  const rows = (await res.json()) as { name?: string; api_key?: string }[];
  const found = rows.find((row) => row.name === 'service_role')?.api_key ?? '';
  if (found === '') throw new Error('could not read the service key from the management API');
  console.log('::add-mask::' + found);
  return found;
}

const service = await serviceKey();
const stamp = Date.now().toString(36);

/**
 * A login this script owns: created, confirmed, given a users row, signed in once,
 * and holding no role. Its own account every run, so nothing shared is touched.
 */
async function makeLogin(label: string): Promise<{ id: string; email: string; password: string }> {
  const email = `${label}-${stamp}@marketak.test`;
  const password = `inv${stamp}Aa1`;
  const res = await fetch(`${url}/auth/v1/admin/users`, {
    method: 'POST',
    headers: { apikey: service, Authorization: `Bearer ${service}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password, email_confirm: true }),
  });
  const body = (await res.json().catch(() => ({}))) as { id?: string };
  if (!res.ok || !body.id) throw new Error(`could not make the ${label} login (${res.status})`);
  const profile = await fetch(`${url}/rest/v1/users`, {
    method: 'POST',
    headers: {
      apikey: service,
      Authorization: `Bearer ${service}`,
      'Content-Type': 'application/json',
      Prefer: 'resolution=merge-duplicates',
    },
    body: JSON.stringify({ id: body.id, auth_provider: 'google', display_name: label, email }),
  });
  if (!profile.ok) throw new Error(`could not make the ${label} profile row (${profile.status})`);
  await signIn(email, password);
  return { id: body.id, email, password };
}

/** The smoke's own admin: made here, granted here, never a fixture another run resets. */
async function makeAdmin(): Promise<{ email: string; password: string }> {
  const admin = await makeLogin('smoke-admin');
  const granted = await fetch(`${url}/rest/v1/user_roles`, {
    method: 'POST',
    headers: {
      apikey: service,
      Authorization: `Bearer ${service}`,
      'Content-Type': 'application/json',
      Prefer: 'resolution=merge-duplicates',
    },
    body: JSON.stringify({ user_id: admin.id, role: 'admin', status: 'approved', decided_at: new Date().toISOString() }),
  });
  if (!granted.ok) throw new Error(`could not grant the smoke's own admin (${granted.status})`);
  return admin;
}

// 1. no session --------------------------------------------------------------
const anon = await fetch(functionUrl, {
  method: 'POST',
  headers: { apikey: key, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email: `nobody-${stamp}@marketak.test` }),
});
report('a call with no session is refused', anon.status === 401, `status ${anon.status}`);

// 2. a role-less account the script made itself ------------------------------
const probe = await makeLogin('probe');
const probeClient = await signIn(probe.email, probe.password);
const probeJwt = (await probeClient.auth.getSession()).data.session?.access_token ?? '';

const refused = await fetch(functionUrl, {
  method: 'POST',
  headers: { apikey: key, Authorization: `Bearer ${probeJwt}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email: `nobody-${stamp}@marketak.test` }),
});
const refusedBody = (await refused.json().catch(() => ({}))) as { error?: string };
report(
  'an account with no role is refused by the deployed function',
  refused.status === 403 && refusedBody.error === 'not_admin',
  `status ${refused.status}, body ${JSON.stringify(refusedBody)}`,
);

// 3. the same account against the admin-only read: the gate inside the database
const gated = await probeClient.rpc('admin_admins_list');
report(
  'the same account cannot read the admin list',
  Boolean(gated.error) && String(gated.error?.code ?? '').includes('42501'),
  `error ${err(gated.error)}, rows ${Array.isArray(gated.data) ? gated.data.length : 'null'}`,
);

// 4. the admin signs in on the deployed site ---------------------------------
const own = await makeAdmin();
const adminEmail = own.email;
const adminPassword = own.password;
const admin = await signIn(adminEmail, adminPassword);
const browser = await chromium.launch();
const page: Page = await browser.newPage({ viewport: { width: 1280, height: 1000 } });
const bodyText = async () => (await page.locator('body').innerText()).replace(/\s+/g, ' ');

await page.goto(`${site}/login/?lang=en`, { waitUntil: 'networkidle' });
await page.locator('input[autocomplete="username"]').fill(adminEmail);
await page.locator('input[autocomplete="current-password"]').fill(adminPassword);
await page.locator('button[type="submit"]').click();
await page.waitForURL((u) => !u.pathname.startsWith('/login'), { timeout: 20000 }).catch(() => undefined);
report('the smoke\'s own admin signs in on the deployed site', !page.url().includes('/login'), page.url());

await page.goto(`${site}/admin/admins/?lang=en`, { waitUntil: 'networkidle' });
report('the admins screen opens for an admin', (await bodyText()).includes('Who is an admin'), page.url());
await page.screenshot({ path: 'smoke-admin-admins.png', fullPage: true });

// 5. the write path, with no email in it ------------------------------------
const target = await makeLogin('grant-target');

await page.goto(`${site}/admin/admins/?lang=en`, { waitUntil: 'networkidle' });
await page.fill('input[name="email"]', target.email);
await page.locator('form#admin-invite-panel button[type="submit"]').click();
// wait for the dialog itself: it is the screen's answer to an address that exists
const asked = page.getByText('already has a login', { exact: false }).first();
const askedShown = await asked.waitFor({ timeout: 20000 }).then(() => true).catch(() => false);
await page.screenshot({ path: 'smoke-admin-confirm.png', fullPage: true });
report(
  'the screen asks before it promotes an account that already exists',
  askedShown && (await bodyText()).includes(target.email),
  askedShown ? `dialog shown for ${target.email}` : (await bodyText()).slice(0, 160),
);

await page.getByRole('button', { name: /Yes, make them an admin/i }).click();
const grantedSentence = page.getByText('so no invite was needed', { exact: false }).first();
const grantedShown = await grantedSentence.waitFor({ timeout: 20000 }).then(() => true).catch(() => false);
await page.screenshot({ path: 'smoke-admin-granted.png', fullPage: true });
report(
  'the confirmed grant lands from the screen',
  grantedShown,
  grantedShown ? 'the screen says the role is on' : (await bodyText()).slice(0, 160),
);

let row: { email?: string; status?: string } | undefined;
for (let attempt = 0; attempt < 10 && !row; attempt += 1) {
  const list = await admin.rpc('admin_admins_list');
  const rows = (list.data ?? []) as { email?: string; status?: string }[];
  row = rows.find((entry) => (entry.email ?? '').toLowerCase() === target.email.toLowerCase());
  if (!row) await new Promise((resolve) => setTimeout(resolve, 2000));
}
report('the role row lands', row?.status === 'approved', `row ${JSON.stringify(row ?? null)}`);

const granted = await signIn(target.email, target.password);
const adminRead = await granted.rpc('admin_admins_list');
report(
  'the new admin passes an admin-only call',
  !adminRead.error && Array.isArray(adminRead.data),
  `error ${err(adminRead.error)}`,
);

// 6. the mail path, which the project's own mailer can refuse ----------------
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
