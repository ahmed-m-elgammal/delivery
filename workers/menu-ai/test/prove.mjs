#!/usr/bin/env node
// Proves both routes against a deployed worker: the secret gate, which provider
// answers, translation on real menu lines, and extraction on a menu image. It
// also checks the thing that matters most: no price may come back that is not
// printed on the menu.
//
//   node test/prove.mjs --url https://marketak-menu-ai.<subdomain>.workers.dev \
//        --secret "$SECRET" --image test/fixtures/menu-ar.png
//
// The printed menu it checks against is web/tests/fixtures/menus/plainmenu.csv,
// the same data the image was rendered from. Exit code 1 means a check failed.

import { readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(HERE, '../../..');
const MENU_CSV = join(REPO, 'web/tests/fixtures/menus/plainmenu.csv');

function parseArgs(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i += 1) {
    const key = argv[i];
    if (key.startsWith('--')) out[key.slice(2)] = argv[i + 1] ?? '';
  }
  return out;
}

const args = parseArgs(process.argv.slice(2));
const WORKER = (args.url ?? process.env.WORKER_URL ?? '').replace(/\/+$/, '');
const SECRET = args.secret ?? process.env.INTERNAL_SHARED_SECRET ?? '';
const IMAGE = resolve(HERE, '..', args.image ?? 'test/fixtures/menu-ar.png');

if (WORKER === '' || SECRET === '') {
  console.error('usage: node test/prove.mjs --url <worker url> --secret <internal secret> [--image path]');
  process.exit(2);
}

/** Printed rows: category, Arabic name, printed price. No commas in this menu. */
function printedMenu() {
  return readFileSync(MENU_CSV, 'utf8')
    .trim()
    .split('\n')
    .slice(1)
    .map((line) => {
      const [category, name, , , price] = line.split(',');
      return { category: category ?? '', name: name ?? '', price: price ?? '' };
    });
}

/** Same rule as src/prices.ts: pounds as printed to integer piasters. */
function piasters(text) {
  const normalized = String(text)
    .replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)))
    .replace(/[^0-9.]/g, '');
  if (!/^\d+(\.\d{1,2})?$/.test(normalized)) return null;
  const [pounds, fraction = ''] = normalized.split('.');
  return Number(pounds) * 100 + Number(fraction.padEnd(2, '0'));
}

const results = [];
function check(name, ok, detail) {
  results.push({ name, ok, detail });
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? ` — ${detail}` : ''}`);
}

async function post(path, headers, body) {
  const response = await fetch(`${WORKER}${path}`, { method: 'POST', headers, body });
  const text = await response.text();
  let json = null;
  try {
    json = JSON.parse(text);
  } catch {
    /* a non-JSON body is a failed check below */
  }
  return { status: response.status, json, text };
}

/** Who answered, in the words the response itself used. */
function answeredBy(body) {
  const answered = (body?.attempts ?? []).filter((attempt) => attempt.outcome === 'answered');
  const skipped = (body?.attempts ?? []).filter((attempt) => attempt.outcome === 'not_configured');
  const failed = (body?.attempts ?? []).filter((attempt) => attempt.outcome === 'failed');
  const parts = [`provider=${body?.provider ?? '?'}`, `model=${body?.model ?? '?'}`];
  if (skipped.length) parts.push(`skipped=${skipped.map((a) => a.provider).join('+')}`);
  if (failed.length) parts.push(`fell_back_from=${failed.map((a) => a.provider).join('+')}`);
  return parts.join(' ');
}

async function main() {
  const menu = printedMenu();
  const printedPrices = new Set(menu.map((row) => piasters(row.price)).filter((value) => value !== null));

  console.log(`worker  ${WORKER}`);
  console.log(`image   ${IMAGE}`);
  console.log(`menu    ${menu.length} printed rows, ${printedPrices.size} distinct prices\n`);

  // 1. the gate
  const noSecret = await post('/translate', { 'content-type': 'application/json' }, '{"text":"شاورما"}');
  check('no secret is rejected', noSecret.status === 401, `http ${noSecret.status}`);

  const wrongSecret = await post(
    '/translate',
    { 'content-type': 'application/json', 'x-internal-secret': 'not-the-secret' },
    '{"text":"شاورما"}',
  );
  check('wrong secret is rejected', wrongSecret.status === 401, `http ${wrongSecret.status}`);

  const healthResponse = await fetch(`${WORKER}/health`, { headers: { 'x-internal-secret': SECRET } });
  const health = healthResponse.status === 200 ? await healthResponse.json() : null;
  check('health answers with the secret', healthResponse.status === 200, `http ${healthResponse.status}`);
  const providers = health?.providers ?? [];
  const configured = providers.filter((entry) => entry.configured).map((entry) => entry.provider);
  check('at least one provider is configured', configured.length > 0, configured.join('+') || 'none');
  console.log(`providers  order=${(health?.order ?? []).join(',')} ${providers
    .map((entry) => `${entry.provider}=${entry.configured ? 'on' : 'off'}`)
    .join(' ')}\n`);

  // 2. translation, on the first four real menu lines
  const lines = menu.slice(0, 4);
  const translations = [];
  for (const line of lines) {
    const response = await post(
      '/translate',
      { 'content-type': 'application/json', 'x-internal-secret': SECRET },
      JSON.stringify({ text: line.name }),
    );
    const translation = response.json?.translation ?? '';
    const ok = response.status === 200 && /[A-Za-z]{3,}/.test(translation) && typeof response.json?.provider === 'string';
    translations.push({ source: line.name, translation, who: answeredBy(response.json) });
    check(`translate "${line.name}"`, ok, ok ? `${translation}  [${answeredBy(response.json)}]` : `http ${response.status} ${response.text.slice(0, 160)}`);
  }

  // 3. extraction on the image
  const image = readFileSync(IMAGE);
  const started = Date.now();
  const extraction = await post(
    '/extract',
    { 'content-type': 'image/png', 'x-internal-secret': SECRET },
    image,
  );
  const seconds = ((Date.now() - started) / 1000).toFixed(1);
  const draft = extraction.json;
  check('extract answers 200', extraction.status === 200, `http ${extraction.status} in ${seconds}s`);
  if (!draft || draft.status !== 'draft') {
    console.error(extraction.text.slice(0, 800));
    return finish();
  }
  console.log(`extraction  ${answeredBy(draft)}\n`);

  const items = Array.isArray(draft.items) ? draft.items : [];
  check('the response names the provider that answered', typeof draft.provider === 'string' && draft.provider !== '');
  check('draft is marked unpublished', draft.published === false && draft.status === 'draft');
  check('most of the menu came back', items.length >= Math.ceil(menu.length * 0.6), `${items.length}/${menu.length} items`);

  const prices = items.flatMap((item) => item.variants ?? []).map((variant) => variant.price);
  const missing = prices.filter((price) => price === null || price === undefined).length;
  const invented = prices.filter((price) => typeof price === 'number' && !printedPrices.has(price));
  check('every price is an integer of piasters', prices.every((p) => p === null || Number.isInteger(p)));
  check('no price that is not printed on the menu', invented.length === 0, `${invented.length} invented`);

  const dashRow = menu.find((row) => row.price === '-');
  const dashItem = dashRow
    ? items.find((item) => (item.name.ar ?? '').includes(dashRow.name))
    : undefined;
  const dashUnreadable = dashRow
    ? (draft.unreadable ?? []).some((entry) => (entry.text ?? '').includes(dashRow.name))
    : false;
  const dashFlagged =
    (dashItem !== undefined && dashItem.variants.every((v) => v.price === null) && dashItem.review?.price === true) ||
    dashUnreadable;
  check(`the printed "-" price is flagged, not guessed (${dashRow?.name ?? '?'})`, dashFlagged,
    dashItem ? JSON.stringify(dashItem.variants) : dashUnreadable ? 'listed as unreadable' : 'not found');

  const flagged = items.filter((item) => item.needs_review === true).length;
  console.log(`\nitems ${items.length}, flagged for review ${flagged}, null prices ${missing}, unreadable lines ${(draft.unreadable ?? []).length}`);
  console.log('\n--- extraction draft ---');
  console.log(JSON.stringify(draft, null, 2));

  return finish(translations, draft);
}

function finish(translations, draft) {
  if (translations) {
    console.log('\n--- translation proof ---');
    for (const pair of translations) console.log(`${pair.source}  ->  ${pair.translation}   [${pair.who}]`);
  }
  if (draft) {
    console.log('\n--- draft as the vendor sees it ---');
    for (const item of draft.items ?? []) {
      const price = item.variants.map((v) => v.price ?? `null(${v.price_text ?? '-'})`).join(' / ');
      const flag = item.needs_review ? '  [review]' : '';
      console.log(`${item.category.ar ?? ''} | ${item.name.ar ?? ''} | ${item.name.en ?? ''} | ${price}${flag}`);
    }
  }
  const failed = results.filter((result) => !result.ok);
  console.log(`\n${results.length - failed.length}/${results.length} checks passed`);
  process.exit(failed.length === 0 ? 0 : 1);
}

await main();
