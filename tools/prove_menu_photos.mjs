#!/usr/bin/env node
// The whole photo path against the deployed gateway, as a real vendor: sign in
// on the test project, upload the rendered menu, read the draft, then print what
// the review screen would show (its own row builder runs on the draft) and how
// many prices land on the row they are printed on. Also checks the gate and who
// can read the stored photo back.
//
//   node tools/prove_menu_photos.mjs --url https://marketak-menu-photos.<sub>.workers.dev \
//     --supabase-url ... --anon-key ... --vendor-email ... --vendor-password ... \
//     --admin-email ... --admin-password ...
//
// Credentials may also come from the environment (GATEWAY_URL, SUPABASE_URL,
// SUPABASE_PUBLISHABLE_KEY, CYCLE_VENDOR_EMAIL, CYCLE_VENDOR_PASSWORD,
// CYCLE_ADMIN_EMAIL, CYCLE_ADMIN_PASSWORD). Nothing secret is printed.

import { readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { problemsOf, rowsFromDraft } from '../web/src/features/menu-photo-import/domain/reviewDraft.ts';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(HERE, '..');
const IMAGE = join(REPO, 'workers/menu-ai/test/fixtures/menu-ar.png');
const MENU_CSV = join(REPO, 'web/tests/fixtures/menus/plainmenu.csv');

const args = Object.fromEntries(
  process.argv.slice(2).flatMap((a, i, all) => (a.startsWith('--') ? [[a.slice(2), all[i + 1] ?? '']] : [])),
);
const pick = (flag, env) => (args[flag] ?? process.env[env] ?? '').replace(/\/+$/, '');
const GATEWAY = pick('url', 'GATEWAY_URL');
const SUPABASE = pick('supabase-url', 'SUPABASE_URL');
const ANON = pick('anon-key', 'SUPABASE_PUBLISHABLE_KEY');
const VENDOR = [pick('vendor-email', 'CYCLE_VENDOR_EMAIL'), pick('vendor-password', 'CYCLE_VENDOR_PASSWORD')];
const ADMIN = [pick('admin-email', 'CYCLE_ADMIN_EMAIL'), pick('admin-password', 'CYCLE_ADMIN_PASSWORD')];
if (![GATEWAY, SUPABASE, ANON, ...VENDOR, ...ADMIN].every(Boolean)) {
  console.error('missing gateway url or Supabase credentials');
  process.exit(2);
}

const results = [];
const check = (name, ok, detail = '') => {
  results.push(ok);
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? ` - ${detail}` : ''}`);
};

async function signIn([email, password]) {
  const response = await fetch(`${SUPABASE}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { apikey: ANON, 'content-type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  const body = await response.json().catch(() => ({}));
  if (!body.access_token) throw new Error(`sign-in failed (http ${response.status})`);
  return body.access_token;
}

const piasters = (text) => {
  const n = String(text).replace(/[٠-٩]/g, (d) => '٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/[^0-9.]/g, '');
  return /^\d+(\.\d{1,2})?$/.test(n) ? Math.round(Number(n) * 100) : null;
};
const printed = readFileSync(MENU_CSV, 'utf8').trim().split('\n').slice(1).map((line) => {
  const [name, , category, , price] = line.split(',');
  return { name, category, price };
});

const upload = (token, body = readFileSync(IMAGE)) =>
  fetch(`${GATEWAY}/photos`, {
    method: 'POST',
    headers: { 'content-type': 'image/png', ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body,
  });
const fetchPhoto = (key, token) =>
  fetch(`${GATEWAY}/photos/${key}`, { headers: token ? { authorization: `Bearer ${token}` } : {} });

const vendorToken = await signIn(VENDOR);
const adminToken = await signIn(ADMIN);

check('no token is refused before anything is read', (await upload(null)).status === 401);

const started = Date.now();
// a secret or deploy set seconds ago can still be landing: wait out 5xx before judging
let response = await upload(vendorToken);
for (let attempt = 0; attempt < 6 && response.status >= 500; attempt += 1) {
  await new Promise((done) => setTimeout(done, 5000));
  response = await upload(vendorToken);
}
const seconds = ((Date.now() - started) / 1000).toFixed(1);
const body = await response.json().catch(() => null);
check('a signed-in vendor upload answers 200', response.status === 200, `http ${response.status} in ${seconds}s${response.ok ? '' : ` ${JSON.stringify(body)}`}`);
if (!response.ok || !body) {
  // tell a bad token from a gateway that holds a different Supabase address or key
  const direct = await fetch(`${SUPABASE}/auth/v1/user`, { headers: { apikey: ANON, authorization: `Bearer ${vendorToken}` } });
  const rest = await fetch(`${SUPABASE}/rest/v1/vendor_staff?select=vendor_id`, { headers: { apikey: ANON, authorization: `Bearer ${vendorToken}` } });
  const staff = await rest.json().catch(() => null);
  const rawUrl = process.env.SUPABASE_URL ?? '';
  const rawKey = process.env.SUPABASE_PUBLISHABLE_KEY ?? '';
  console.log(`secret shape: url ends with slash ${/\/$/.test(rawUrl)}, url has whitespace ${/\s/.test(rawUrl)}, key has whitespace ${/\s/.test(rawKey)}, key length ${rawKey.length}`);
  console.log(`diagnosis: Supabase says /auth/v1/user http ${direct.status}, vendor_staff http ${rest.status} with ${Array.isArray(staff) ? staff.length : '?'} row(s) for this vendor; the gateway answered ${response.status}`);
  process.exit(1);
}

check('the photo is filed under a restaurant in the private bucket', /^menus\/[0-9a-f-]{36}\/[0-9a-f-]{36}\.png$/.test(body.photo_key), body.photo_key);
check('the draft is marked unpublished', body.published === false && body.draft?.published === false);

const vendorGet = await fetchPhoto(body.photo_key, vendorToken);
const stored = Buffer.from(await vendorGet.arrayBuffer());
check('the owning vendor reads the stored photo back, byte for byte', vendorGet.status === 200 && stored.equals(readFileSync(IMAGE)));
check('an admin can read it too', (await fetchPhoto(body.photo_key, adminToken)).status === 200);
check('no token cannot read it', (await fetchPhoto(body.photo_key, null)).status === 401);

// The customer app does not use that route. It builds the public one from the
// stored key (packages/catalog/lib/src/domain/menu_photo.dart:
// `<base>/menu/<vendor>/<file>`, the key with its `menus/` prefix dropped), and
// it carries no token, so this is the read a customer's phone makes.
const publicPath = body.photo_key.replace(/^menus\//, '');
const publicGet = await fetch(`${GATEWAY}/menu/${publicPath}`);
const publicBody = publicGet.ok ? Buffer.from(await publicGet.arrayBuffer()) : Buffer.alloc(0);
check('the customer app reads the photo with no token, at the route it builds', publicGet.status === 200
  && (publicGet.headers.get('content-type') ?? '').startsWith('image/')
  && publicBody.equals(readFileSync(IMAGE)),
  `${publicGet.status} ${publicGet.headers.get('content-type')} ${publicBody.byteLength} bytes`);
const missingGet = await fetch(`${GATEWAY}/menu/${publicPath.replace(/[^/]+$/, 'gone.png')}`);
check('a photo that is not there answers 404, so the app can draw its placeholder', missingGet.status === 404, `${missingGet.status}`);

// what the review screen shows
const { rows, unreadable } = rowsFromDraft(body.draft);
const blocked = rows.filter((row) => problemsOf(row).length > 0);
const doubt = rows.filter((row) => row.doubt);
console.log(`\nreview screen: ${rows.length} rows from ${printed.length} printed lines`);
console.log(`  ready to send ${rows.length - blocked.length}, need a fix before sending ${blocked.length}, tagged "please check" ${doubt.length}, lines the model could not read ${unreadable}`);
check('most of the menu reaches the review screen', rows.length >= Math.ceil(printed.length * 0.6), `${rows.length}/${printed.length}`);

// how many prices land on the right row, matched by name so a missing row does not shift the rest
const norm = (s) => String(s).replace(/\s+/g, '').replace(/[ًٌٍَُِّْـ]/g, '');
let aligned = 0;
let wrong = 0;
const lines = [];
for (const line of printed) {
  const row = rows.find((r) => norm(r.nameAr) === norm(line.name));
  const want = piasters(line.price);
  const got = row ? piasters(row.sizes[0]?.price ?? '') : null;
  const verdict = !row ? 'missing' : want === null ? (got === null ? 'ok (no price printed, left empty)' : 'wrong (price invented)') : got === want ? 'ok' : got === null ? 'empty' : 'wrong';
  if (verdict.startsWith('ok')) aligned += 1;
  if (verdict.startsWith('wrong')) wrong += 1;
  lines.push(`  ${verdict.padEnd(36)} ${line.name} | printed ${line.price} | review shows ${row ? row.sizes.map((s) => s.price || '(empty)').join(' / ') : '-'}${row?.doubt ? ' | tagged check' : ''}`);
}
console.log(`\nprice alignment: ${aligned}/${printed.length} on the right row, ${wrong} wrong`);
console.log(lines.join('\n'));
check('no wrong price lands on a row (empty and flagged is fine, wrong is not)', wrong === 0, `${wrong} wrong`);

const failed = results.filter((ok) => !ok).length;
console.log(`\n${results.length - failed}/${results.length} checks passed`);
process.exit(failed === 0 ? 0 : 1);
