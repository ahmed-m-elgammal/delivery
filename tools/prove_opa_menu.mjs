#!/usr/bin/env node
// Real input, not a rendered one: two phone photos of one printed Arabic menu
// (OPA!). Uploads each page through the deployed gateway as the cycle vendor,
// then compares what the review screen would show with the prices read by eye
// in web/tests/fixtures/menus/opa-truth.json. It reports, it does not grade: it
// exits red only when an upload itself breaks.
//
//   OPA_DIR=<folder with opa-page1.jpg and opa-page2.jpg>  (default web/tests/fixtures/menus)
//   plus the same environment as tools/prove_menu_photos.mjs.

import { existsSync, readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { problemsOf, rowsFromDraft } from '../web/src/features/menu-photo-import/domain/reviewDraft.ts';

const REPO = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const DIR = process.env.OPA_DIR || join(REPO, 'web/tests/fixtures/menus');
const truth = JSON.parse(readFileSync(join(REPO, 'web/tests/fixtures/menus/opa-truth.json'), 'utf8')).pages;
const env = (k) => (process.env[k] ?? '').replace(/\/+$/, '');
const GATEWAY = env('GATEWAY_URL');
const SUPABASE = env('SUPABASE_URL');
const ANON = env('SUPABASE_PUBLISHABLE_KEY');
if (![GATEWAY, SUPABASE, ANON, env('CYCLE_VENDOR_EMAIL'), env('CYCLE_VENDOR_PASSWORD')].every(Boolean)) {
  console.error('missing gateway url or Supabase credentials');
  process.exit(2);
}
const files = ['1', '2'].map((n) => join(DIR, `opa-page${n}.jpg`));
if (!files.every(existsSync)) {
  console.log(`skipped: the two OPA photos are not in ${DIR}`);
  process.exit(0);
}

const auth = await fetch(`${SUPABASE}/auth/v1/token?grant_type=password`, {
  method: 'POST',
  headers: { apikey: ANON, 'content-type': 'application/json' },
  body: JSON.stringify({ email: env('CYCLE_VENDOR_EMAIL'), password: env('CYCLE_VENDOR_PASSWORD') }),
}).then((r) => r.json());
if (!auth.access_token) {
  console.error('vendor sign-in failed');
  process.exit(1);
}

const norm = (s) =>
  String(s).replace(/[ًٌٍَُِّْـ]/g, '').replace(/[أإآ]/g, 'ا').replace(/ى/g, 'ي').replace(/ة/g, 'ه').replace(/\s+/g, '');
const grams = (s) => {
  const out = new Map();
  for (let i = 0; i < s.length - 1; i += 1) out.set(s.slice(i, i + 2), (out.get(s.slice(i, i + 2)) ?? 0) + 1);
  return out;
};
const similarity = (a, b) => {
  if (a === b) return 1;
  const ga = grams(a);
  const gb = grams(b);
  let hit = 0;
  for (const [g, n] of ga) hit += Math.min(n, gb.get(g) ?? 0);
  return (2 * hit) / Math.max(1, a.length - 1 + (b.length - 1));
};
const num = (t) => {
  const n = String(t).replace(/[٠-٩]/g, (d) => '٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/[^0-9.]/g, '');
  return n === '' ? null : Number(n);
};

const total = { printed: 0, found: 0, exact: 0, partial: 0, wrong: 0, blankInvented: 0, extra: 0, rows: 0, needFix: 0, doubt: 0 };
for (const [index, file] of files.entries()) {
  const page = String(index + 1);
  let response = await fetch(`${GATEWAY}/photos`, {
    method: 'POST',
    headers: { 'content-type': 'image/jpeg', authorization: `Bearer ${auth.access_token}` },
    body: readFileSync(file),
  });
  for (let attempt = 0; attempt < 4 && response.status >= 500; attempt += 1) {
    await new Promise((done) => setTimeout(done, 5000));
    response = await fetch(`${GATEWAY}/photos`, {
      method: 'POST',
      headers: { 'content-type': 'image/jpeg', authorization: `Bearer ${auth.access_token}` },
      body: readFileSync(file),
    });
  }
  const body = await response.json().catch(() => null);
  console.log(`\n=== page ${page}: upload http ${response.status}`);
  if (!response.ok || !body) {
    console.log(JSON.stringify(body));
    process.exitCode = 1;
    continue;
  }
  const { rows, unreadable } = rowsFromDraft(body.draft);
  const used = new Set();
  total.rows += rows.length;
  total.needFix += rows.filter((r) => problemsOf(r).length > 0).length;
  total.doubt += rows.filter((r) => r.doubt).length;
  console.log(`review screen: ${rows.length} rows for ${truth[page].length} printed items, ${unreadable} unreadable lines`);
  for (const [name, prices] of truth[page]) {
    total.printed += 1;
    let best = -1;
    let score = 0;
    rows.forEach((row, i) => {
      if (used.has(i)) return;
      const s = similarity(norm(row.nameAr || row.nameEn), norm(name));
      if (s > score) [best, score] = [i, s];
    });
    if (best < 0 || score < 0.6) {
      console.log(`  MISSING  ${name} | printed ${prices.map((p) => p ?? '....').join('/')}`);
      continue;
    }
    used.add(best);
    total.found += 1;
    const row = rows[best];
    const got = row.sizes.map((s) => num(s.price)).filter((n) => n !== null);
    const want = prices.filter((p) => p !== null);
    const hasBlank = prices.includes(null);
    const right = got.filter((g) => want.includes(g)).length;
    const verdict =
      got.length === want.length && right === want.length ? 'EXACT' : right > 0 && right === got.length ? 'PARTIAL' : got.length === 0 ? 'NOPRICE' : 'WRONG';
    if (verdict === 'EXACT') total.exact += 1;
    else if (verdict === 'PARTIAL') total.partial += 1;
    else if (verdict === 'WRONG') total.wrong += 1;
    if (hasBlank && got.length > want.length) total.blankInvented += 1;
    console.log(
      `  ${verdict.padEnd(7)} ${name} | printed ${prices.map((p) => p ?? '....').join('/')} | shows "${row.nameAr}" ${row.sizes.map((s) => `${s.label ? `${s.label}:` : ''}${s.price || '(empty)'}`).join(' / ')}${row.doubt ? ' | tagged check' : ''}`,
    );
  }
  const extras = rows.filter((_, i) => !used.has(i));
  total.extra += extras.length;
  for (const row of extras) console.log(`  EXTRA    "${row.nameAr || row.nameEn}" ${row.sizes.map((s) => s.price || '(empty)').join('/')} (no printed item matches; ingredient line or split row?)`);
}
console.log(
  `\nTOTAL: printed ${total.printed}, review rows ${total.rows}, matched ${total.found}, price exact ${total.exact}, partial ${total.partial}, wrong ${total.wrong}, invented where printed blank ${total.blankInvented}, extra rows ${total.extra}, rows needing a fix ${total.needFix}, tagged check ${total.doubt}`,
);
