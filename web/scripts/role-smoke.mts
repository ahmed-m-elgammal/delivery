// Role smoke against the live dashboard and the Supabase project it is built
// for. Uses only the seeded cycle accounts (cycle-vendor, cycle-admin) and the
// public client key. Read-only: the one RPC it calls uses a random id, so
// nothing is created, approved or changed. Passwords come from the environment
// and are never printed. Exits 1 if any expectation fails.
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { chromium, type Page } from 'playwright';

const need = (name: string): string => {
  const value = process.env[name];
  if (!value) throw new Error(`missing ${name}`);
  return value;
};
const url = need('SUPABASE_URL');
const key = need('SUPABASE_PUBLISHABLE_KEY');
const site = (process.env.SMOKE_SITE ?? 'https://marketak-dashboard.pages.dev').replace(/\/$/, '');
const NO_SUCH_EDIT = '00000000-0000-4000-8000-000000000001';

let failures = 0;
function report(step: string, ok: boolean, observed: string) {
  if (!ok) failures += 1;
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${observed}`);
}
const fresh = (): SupabaseClient => createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
const err = (e: { code?: string; message?: string } | null) => (e ? `${e.code ?? '?'} ${e.message ?? ''}`.trim() : 'none');

async function signIn(email: string, password: string): Promise<SupabaseClient> {
  const client = fresh();
  const { error } = await client.auth.signInWithPassword({ email, password });
  if (error) throw new Error(`sign-in failed (${error.code ?? error.status})`);
  return client;
}

async function count(client: SupabaseClient, table: string) {
  const { count: n, error } = await client.from(table).select('*', { count: 'exact', head: true });
  return { n: n ?? 0, error };
}

const vendorEmail = need('CYCLE_VENDOR_EMAIL');
const adminEmail = need('CYCLE_ADMIN_EMAIL');
const vendor = await signIn(vendorEmail, need('CYCLE_VENDOR_PASSWORD'));
const admin = await signIn(adminEmail, need('CYCLE_ADMIN_PASSWORD'));
const guest = fresh();

// data side: what each role can read, by row counts only (no row content is printed)
for (const table of ['users', 'user_roles', 'vendor_staff', 'item_edits']) {
  const g = await count(guest, table);
  report(`guest reads no rows of ${table}`, g.n === 0, `rows ${g.n}, error ${err(g.error)}`);
}
const vUsers = await count(vendor, 'users');
report('vendor sees at most their own users row', vUsers.n <= 1, `rows ${vUsers.n}, error ${err(vUsers.error)}`);
const vRoles = await vendor.from('user_roles').select('role');
const vendorRoles = ((vRoles.data ?? []) as { role: string }[]).map((r) => r.role);
report('vendor has no admin role', !vendorRoles.includes('admin'), `roles ${vendorRoles.join(',') || 'none'}`);
const aRoles = await admin.from('user_roles').select('role');
const adminRoles = ((aRoles.data ?? []) as { role: string }[]).map((r) => r.role);
report('admin has the admin role', adminRoles.includes('admin'), `roles ${adminRoles.join(',') || 'none'}`);
const aUsers = await count(admin, 'users');
report('admin reads more than the vendor does', aUsers.n > vUsers.n, `admin rows ${aUsers.n}, vendor rows ${vUsers.n}`);

// admin-only function: the vendor and the guest are refused before the id is even looked up
for (const [who, client] of [['vendor', vendor], ['guest', guest]] as const) {
  const r = await client.rpc('approve_item_edit', { p_edit_id: NO_SUCH_EDIT });
  report(`${who} cannot call approve_item_edit`, !!r.error && r.error.code === '42501', `error ${err(r.error)}`);
}
const a = await admin.rpc('approve_item_edit', { p_edit_id: NO_SUCH_EDIT });
report('admin passes the admin check (then finds no such edit)', !!a.error && a.error.code !== '42501', `error ${err(a.error)}`);

// screen side: the real login form on the live site
async function login(page: Page, email: string, password: string) {
  await page.goto(`${site}/login/?lang=en`, { waitUntil: 'networkidle' });
  await page.locator('input[autocomplete="username"]').fill(email);
  await page.locator('input[autocomplete="current-password"]').fill(password);
  await page.locator('button[type="submit"]').click();
  await page.waitForURL((u) => !u.pathname.startsWith('/login'), { timeout: 20000 }).catch(() => undefined);
}
const bodyText = async (page: Page) => (await page.locator('body').innerText()).replace(/\s+/g, ' ');

const browser = await chromium.launch();
try {
  const guestPage = await (await browser.newContext()).newPage();
  await guestPage.goto(`${site}/admin/approvals/?lang=en`, { waitUntil: 'networkidle' });
  await guestPage.waitForTimeout(2000);
  report('guest sent to the sign-in screen from /admin/approvals/', new URL(guestPage.url()).pathname.startsWith('/login'), `path ${new URL(guestPage.url()).pathname}`);

  const vp = await (await browser.newContext()).newPage();
  await login(vp, vendorEmail, need('CYCLE_VENDOR_PASSWORD'));
  // the vendor screens render after the vendor session read (vendor, branch)
  await vp.locator('nav').first().waitFor({ timeout: 15000 }).catch(() => undefined);
  const vPath = new URL(vp.url()).pathname;
  report('vendor lands in the vendor view', vPath === '/' && (await vp.locator('nav').count()) > 0, `path ${vPath}`);
  // the header shows the vendor read from the database (seeded as Pizza Corner), not a fixture name
  const headerText = (await vp.locator('header').first().innerText().catch(() => '')).trim();
  report(
    'vendor header shows the vendor name from the database',
    headerText.includes('Pizza Corner') || headerText.includes('بيتزا كورنر'),
    `header text ${headerText.length} chars`,
  );
  await vp.screenshot({ path: 'smoke-vendor.png' });
  await vp.goto(`${site}/admin/approvals/?lang=en`, { waitUntil: 'networkidle' });
  await vp.waitForTimeout(3000);
  const vAdminText = await bodyText(vp);
  const vButtons = await vp.getByRole('button', { name: /^Approve$/ }).count();
  report('vendor is sent home from /admin/approvals/', new URL(vp.url()).pathname === '/', `path ${new URL(vp.url()).pathname}`);
  report('vendor sees no Approve button (Reject is a normal vendor order action)', vButtons === 0, `buttons ${vButtons}, page text ${vAdminText.length} chars`);
  await vp.screenshot({ path: 'smoke-vendor-admin.png' });

  const ap = await (await browser.newContext()).newPage();
  await login(ap, adminEmail, need('CYCLE_ADMIN_PASSWORD'));
  await ap.goto(`${site}/admin/?lang=en`, { waitUntil: 'networkidle' });
  await ap.waitForTimeout(3000);
  report('admin opens /admin/', new URL(ap.url()).pathname.startsWith('/admin'), `path ${new URL(ap.url()).pathname}`);
  await ap.screenshot({ path: 'smoke-admin.png' });
  await ap.goto(`${site}/admin/approvals/?lang=en`, { waitUntil: 'networkidle' });
  await ap.waitForTimeout(3000);
  report('admin opens /admin/approvals/', new URL(ap.url()).pathname.startsWith('/admin/approvals'), `path ${new URL(ap.url()).pathname}`);
  await ap.screenshot({ path: 'smoke-admin-approvals.png' });
} finally {
  await browser.close();
}

console.log(failures === 0 ? 'ALL PASS' : `${failures} FAILED`);
process.exit(failures === 0 ? 0 : 1);
