#!/usr/bin/env node
// Proves both routes against a deployed worker: the secret gate, translation on
// real menu lines, and extraction on a menu image. It also measures the thing
// that matters most on a real menu: how many returned prices land on the row
// they are printed on, and whether any price is one the menu never printed.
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

/** Printed rows: Arabic name, category, printed price. No commas in this menu. */
function printedMenu() {
  return readFileSync(MENU_CSV, 'utf8')
    .trim()
    .split('\n')
    .slice(1)
    .map((line) => {
      const [name, , category, , price] = line.split(',');
      return { name: name ?? '', category: category ?? '', price: price ?? '' };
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

/**
 * A secret set seconds ago can still be propagating: until it lands the worker
 * either has no secret (500 not_configured) or still has the previous one (401).
 * Neither is a real failure, so wait them out before judging anything.
 */
async function waitForSecret(secret) {
  for (let attempt = 0; attempt < 12; attempt += 1) {
    const probe = await post('/translate', { 'content-type': 'application/json', 'x-internal-secret': secret }, '{"text":"x"}');
    if (probe.status !== 500 && probe.status !== 401) return attempt;
    await new Promise((done) => setTimeout(done, 5000));
  }
  return -1;
}

async function main() {
  const menu = printedMenu();
  const printedPrices = new Set(menu.map((row) => piasters(row.price)).filter((value) => value !== null));

  console.log(`worker  ${WORKER}`);
  console.log(`image   ${IMAGE}`);
  console.log(`menu    ${menu.length} printed rows, ${printedPrices.size} distinct prices\n`);

  // 1. the gate (the secret can take a few seconds to land after a deploy)
  const waited = await waitForSecret(SECRET);
  check('the secret reaches the worker', waited >= 0, waited >= 0 ? `after ${waited * 5}s` : 'never');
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
  console.log(`health     provider=${health?.provider ?? '?'} translate=${health?.models?.translate ?? '?'} extract=${health?.models?.extract ?? '?'} object_input=${health?.object_input ?? '?'}\n`);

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
    const ok = response.status === 200 && /[A-Za-z]{3,}/.test(translation) && typeof response.json?.model === 'string';
    translations.push({ source: line.name, translation });
    check(`translate "${line.name}"`, ok, ok ? translation : `http ${response.status} ${response.text.slice(0, 160)}`);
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
  const chunkSummary = (draft.chunks ?? []).map((chunk) => `${chunk.chunk}:${chunk.items}${chunk.failed ? `(${chunk.failed})` : ''}`).join(' ');
  console.log(`extraction model=${draft.model} ${seconds}s passes=${chunkSummary || 'none'}\n`);

  const items = Array.isArray(draft.items) ? draft.items : [];
  check('the response names the model that answered', typeof draft.model === 'string' && draft.model !== '');
  check('draft is marked unpublished', draft.published === false && draft.status === 'draft');
  check('most of the menu came back', items.length >= Math.ceil(menu.length * 0.6), `${items.length}/${menu.length} items`);

  const prices = items.flatMap((item) => item.variants ?? []).map((variant) => variant.price);
  const invented = prices.filter((price) => typeof price === 'number' && !printedPrices.has(price));
  check('every price is an integer of piasters', prices.every((p) => p === null || Number.isInteger(p)));
  check('no price that is not printed on the menu', invented.length === 0, `${invented.length} invented`);

  // the real risk on a dense menu: a price that belongs to the next row
  const rows = items.map((item, index) => ({
    printed: menu[index] ? piasters(menu[index].price) : null,
    got: item.variants?.[0]?.price ?? null,
    name: item.name?.ar ?? '',
  }));
  const aligned = rows.filter((row) => row.printed !== null && row.printed === row.got).length;
  const shifted = rows.filter((row) => row.printed !== null && row.got !== null && row.printed !== row.got);
  console.log(`row alignment  ${aligned}/${menu.length} prices land on the row they are printed on`);
  for (const row of shifted) console.log(`   shifted: ${row.name} printed ${row.printed / 100} EGP, got ${row.got / 100}`);

  const dashRow = menu.find((row) => row.price === '-');
  const dashItem = dashRow ? items.find((item) => (item.name.ar ?? '').includes(dashRow.name)) : undefined;
  const dashUnreadable = dashRow
    ? (draft.unreadable ?? []).some((entry) => (entry.text ?? '').includes(dashRow.name))
    : false;
  const dashFlagged =
    dashUnreadable || (dashItem !== undefined && dashItem.variants.every((v) => v.price === null && v.needs_review === true));
  check(`the printed "-" price comes back flagged, not guessed (${dashRow?.name ?? '?'})`, dashFlagged,
    dashItem ? JSON.stringify(dashItem.variants) : dashUnreadable ? 'listed as unreadable' : 'not found');

  console.log(`\nitems ${items.length}, flagged ${draft.counts?.flagged ?? '?'}, need the other language ${draft.counts?.needs_translation ?? '?'}, unreadable lines ${(draft.unreadable ?? []).length}`);
  console.log('\n--- extraction draft ---');
  console.log(JSON.stringify(draft, null, 2));

  return finish(translations, draft);
}

function finish(translations, draft) {
  if (translations) {
    console.log('\n--- translation proof ---');
    for (const pair of translations) console.log(`${pair.source}  ->  ${pair.translation}`);
  }
  if (draft) {
    console.log('\n--- draft as the vendor sees it ---');
    for (const item of draft.items ?? []) {
      const price = item.variants.map((v) => v.price ?? `null(${v.price_text ?? '-'})`).join(' / ');
      const flags = [item.needs_review ? 'review' : '', item.needs_translation?.length ? `needs ${item.needs_translation.join('+')}` : '']
        .filter(Boolean)
        .join(', ');
      console.log(`${item.category.ar ?? ''} | ${item.name.ar ?? ''} | ${item.name.en ?? ''} | ${price}${flags ? `  [${flags}]` : ''}`);
    }
  }
  const failed = results.filter((result) => !result.ok);
  console.log(`\n${results.length - failed.length}/${results.length} checks passed`);
  process.exit(failed.length === 0 ? 0 : 1);
}

await main();
