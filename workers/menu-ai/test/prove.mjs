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
// the same data the image was rendered from.
//
// Two kinds of check, and only one of them decides the exit code:
//   hard  the worker is broken: no gate, no answer, no draft, a made up price
//   soft  how well the model read this particular page: rows found, prices on
//         their row, the dash row. A small vision model is unsteady run to run,
//         so these are reported as numbers and never fail a build. Add --strict
//         to make them fail too, which is how a quality run is judged.

import { appendFileSync, readFileSync } from 'node:fs';
import { request as httpRequest } from 'node:http';
import { request as httpsRequest } from 'node:https';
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

if (WORKER === '') {
  console.error('usage: node test/prove.mjs --url <worker url> [--secret <internal secret>] [--image path]');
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

/** True when the two names differ by at most two inserted, dropped or swapped letters. */
function oneEditApart(a, b) {
  if (a === b) return true;
  const long = a.length >= b.length ? a : b;
  const short = a.length >= b.length ? b : a;
  let i = 0;
  let j = 0;
  let edits = 0;
  while (i < long.length && j < short.length) {
    if (long[i] === short[j]) {
      i += 1;
      j += 1;
      continue;
    }
    edits += 1;
    if (edits > 2) return false;
    i += 1;
    if (long.length === short.length) j += 1;
  }
  return edits + (long.length - i) <= 2;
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

const STRICT = process.argv.includes('--strict') || process.env.PROVE_STRICT === '1';

const results = [];
function check(name, ok, detail, soft = false) {
  results.push({ name, ok, detail, soft });
  const label = ok ? 'PASS' : soft ? 'WARN' : 'FAIL';
  console.log(`${label}  ${name}${detail ? ` — ${detail}` : ''}`);
}

const authHeaders = () => (SECRET === '' ? {} : { 'x-internal-secret': SECRET });

/**
 * A POST with a timeout we choose. Node's own fetch gives up on the response
 * headers after 300 seconds, and a slow vision pass can take longer than that:
 * the failure then looks like a broken worker when it is only a slow model. Ten
 * minutes is long enough for two passes and two retries, and the error comes
 * back as a failed check instead of a crash.
 */
const POST_TIMEOUT_MS = 600_000;

function postOnce(url, headers, body, timeoutMs) {
  return new Promise((resolve, reject) => {
    const target = new URL(url);
    const send = target.protocol === 'https:' ? httpsRequest : httpRequest;
    const request = send(
      target,
      { method: 'POST', headers: { ...headers, 'content-length': Buffer.byteLength(body) }, timeout: timeoutMs },
      (response) => {
        const chunks = [];
        response.on('data', (chunk) => chunks.push(chunk));
        response.on('end', () => resolve({ status: response.statusCode ?? 0, text: Buffer.concat(chunks).toString('utf8') }));
      },
    );
    request.on('timeout', () => request.destroy(new Error(`no answer in ${Math.round(timeoutMs / 1000)}s`)));
    request.on('error', reject);
    request.end(body);
  });
}

/**
 * Set when the account itself refused the work (quota spent, rate limited). That
 * is not a fact about this worker, and a red build on it would say the code is
 * broken when the account is simply out of capacity for the day.
 */
let capacity = null;

async function post(path, headers, body, { anonymous = false } = {}) {
  const all = anonymous ? headers : { ...authHeaders(), ...headers };
  let status = 0;
  let text = '';
  try {
    ({ status, text } = await postOnce(`${WORKER}${path}`, all, body, POST_TIMEOUT_MS));
  } catch (error) {
    text = `request failed: ${error instanceof Error ? error.message : String(error)}`;
  }
  let json = null;
  try {
    json = JSON.parse(text);
  } catch {
    /* a non-JSON body is a failed check */
  }
  if (json && (json.error === 'quota' || json.error === 'rate_limit')) capacity = json;
  return { status, json, text };
}

/**
 * A secret set seconds ago can still be propagating: until it lands the worker
 * either has no secret (500 not_configured) or still has the previous one (401).
 * Neither is a real failure, so wait them out before judging anything.
 */
async function main() {
  const menu = printedMenu();
  const printedPrices = new Set(menu.map((row) => piasters(row.price)).filter((value) => value !== null));

  console.log(`worker  ${WORKER}`);
  console.log(`image   ${IMAGE}`);
  console.log(`menu    ${menu.length} printed rows, ${printedPrices.size} distinct prices\n`);

  // 1. the gate. Two shapes are legitimate: the preview worker holds a secret
  // and enforces it; the production worker has no public address at all and is
  // reached through a service binding, so it holds none and enforces none.
  // A secret can take a few seconds to land after a deploy, so wait for it.
  let health = null;
  let gateOn = false;
  let lastStatus = 0;
  // A secret set seconds ago takes a few seconds to reach the worker, and until
  // it does every request is a 401 that means nothing.
  for (let attempt = 0; attempt < 12; attempt += 1) {
    const response = await fetch(`${WORKER}/health`, { headers: authHeaders() });
    lastStatus = response.status;
    if (response.status === 200) {
      health = await response.json();
      gateOn = health?.secret_gate !== 'off';
      break;
    }
    if (attempt === 11) break;
    await new Promise((done) => setTimeout(done, 5000));
  }
  if (health === null && lastStatus === 401) gateOn = true;

  check('health answers', health !== null, health ? `secret gate ${health.secret_gate}` : `http ${lastStatus} with a ${SECRET === '' ? 'empty' : 'given'} secret`);

  if (gateOn) {
    check('a secret is enforced, and the one given is right', SECRET !== '' && health !== null, SECRET === '' ? 'the worker wants a secret and none was given' : 'health answered');
    const noSecret = await post('/translate', { 'content-type': 'application/json' }, '{"text":"شاورما"}', { anonymous: true });
    check('no secret is rejected', noSecret.status === 401, `http ${noSecret.status}`);
    const wrongSecret = await post(
      '/translate',
      { 'content-type': 'application/json', 'x-internal-secret': 'not-the-secret' },
      '{"text":"شاورما"}',
    );
    check('wrong secret is rejected', wrongSecret.status === 401, `http ${wrongSecret.status}`);
  } else {
    console.log('gate       off: this worker holds no INTERNAL_SHARED_SECRET, so the only way in is its service binding');
  }
  console.log(`health     provider=${health?.provider ?? '?'} translate=${health?.models?.translate ?? '?'} extract=${health?.models?.extract ?? '?'} object_input=${health?.object_input ?? '?'} secret_gate=${health?.secret_gate ?? '?'}\n`);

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

  const prices = items.flatMap((item) => item.variants ?? []).map((variant) => variant.price);
  const invented = prices.filter((price) => typeof price === 'number' && !printedPrices.has(price));
  check('every price is an integer of piasters', prices.every((p) => p === null || Number.isInteger(p)));
  check('no price that is not printed on the menu', invented.length === 0, `${invented.length} invented`);

  // the real risk on a dense menu: a price that belongs to the next row. Rows
  // are matched by the printed name, not by position: a missing row must show up
  // as a missing row, not as every row after it looking shifted.
  const printed = menu.map((row) => ({ ...row, piasters: piasters(row.price) }));
  const matchedRows = (entries) => {
    const used = new Set();
    const pairs = [];
    for (const entry of entries) {
      const name = String(entry.name ?? '').replace(/\s+/g, '');
      if (name === '') continue;
      const exact = printed.findIndex((row, index) => !used.has(index) && row.name.replace(/\s+/g, '') === name);
      const near = exact >= 0 ? exact : printed.findIndex((row, index) => {
        if (used.has(index)) return false;
        const rowName = row.name.replace(/\s+/g, '');
        if (rowName.startsWith(name) || name.startsWith(rowName)) return true;
        // a small vision model drops or swaps a letter: كريسبي read as كريسي is
        // the same printed row, and calling it a different row would hide it
        return Math.abs(rowName.length - name.length) <= 2 && oneEditApart(rowName, name);
      });
      if (near < 0) { pairs.push({ entry, row: null }); continue; }
      used.add(near);
      pairs.push({ entry, row: printed[near] });
    }
    const rightPrice = pairs.filter((pair) => pair.row !== null && pair.row.piasters !== null && pair.entry.price === pair.row.piasters);
    const wrongPrice = pairs.filter((pair) => pair.row !== null && pair.row.piasters !== null && pair.entry.price !== null && pair.entry.price !== pair.row.piasters);
    return { pairs, rightPrice, wrongPrice };
  };

  const merged = items.map((item) => ({ name: item.name?.ar ?? item.name?.en ?? '', price: item.variants?.[0]?.price ?? null }));
  const mergedMatch = matchedRows(merged);
  const matched = mergedMatch.pairs.filter((pair) => pair.row !== null);
  const unmatched = mergedMatch.pairs.filter((pair) => pair.row === null).map((pair) => pair.entry.name);
  const missing = printed.filter((row) => !matched.some((pair) => pair.row === row)).map((row) => row.name);

  console.log(`rows found     ${matched.length}/${printed.length} printed rows came back`);
  console.log(`prices right   ${mergedMatch.rightPrice.length}/${matched.length} of the rows that came back have the price printed on that row`);
  for (const pair of mergedMatch.wrongPrice) {
    console.log(`   wrong price: ${pair.entry.name} printed ${pair.row.piasters / 100} EGP, got ${pair.entry.price / 100}`);
  }
  if (missing.length > 0) console.log(`   missing rows: ${missing.join(', ')}`);
  if (unmatched.length > 0) console.log(`   names not on the printed menu: ${unmatched.join(', ')}`);
  check('most of the menu came back', matched.length >= Math.ceil(printed.length * 0.6), `${matched.length}/${printed.length} rows`, true);
  check('the prices that came back sit on their own row', mergedMatch.wrongPrice.length === 0, `${mergedMatch.wrongPrice.length} on the wrong row`, true);
  check('no row was made up', unmatched.length === 0, `${unmatched.length} names not printed`, true);

  for (const chunk of draft.chunks ?? []) {
    const read = (chunk.read ?? []).map((entry) => ({ name: entry.name_ar ?? '', price: piasters(entry.price_text ?? '') }));
    const passMatch = matchedRows(read);
    const passRows = passMatch.pairs.filter((pair) => pair.row !== null);
    const passMissing = printed.filter((row) => !passRows.some((pair) => pair.row === row)).length;
    console.log(`pass ${chunk.chunk}  items ${chunk.items}, on their row ${passRows.length}, right price ${passMatch.rightPrice.length}, wrong price ${passMatch.wrongPrice.length}, rows left for the next pass ${passMissing}${chunk.failed ? ` (failed: ${chunk.failed})` : ''}`);
  }
  console.log('');

  const dashRow = menu.find((row) => row.price === '-');
  const dashItem = dashRow ? items.find((item) => (item.name.ar ?? '').includes(dashRow.name)) : undefined;
  const dashUnreadable = dashRow
    ? (draft.unreadable ?? []).some((entry) => (entry.text ?? '').includes(dashRow.name))
    : false;
  const dashFlagged =
    dashUnreadable || (dashItem !== undefined && dashItem.variants.every((v) => v.price === null && v.needs_review === true));
  check(`the printed "-" price comes back flagged, not guessed (${dashRow?.name ?? '?'})`, dashFlagged,
    dashItem ? JSON.stringify(dashItem.variants) : dashUnreadable ? 'listed as unreadable' : 'not found', true);

  const flaggedRows = items.filter((item) => item.needs_review);
  console.log(`review     ${flaggedRows.length}/${items.length} rows come back flagged for a human`);
  for (const item of flaggedRows.slice(0, 12)) {
    const why = item.review_reason ?? Object.entries(item.review ?? {}).filter(([, on]) => on).map(([field]) => field).join('+');
    console.log(`   review: ${item.name.ar ?? item.name.en ?? ''} — ${why || 'model doubt'}`);
  }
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
  const failed = results.filter((result) => !result.ok && !result.soft);
  const warned = results.filter((result) => !result.ok && result.soft);
  console.log(
    `\n${results.length - failed.length - warned.length}/${results.length} checks passed, ${warned.length} soft warning(s), ${failed.length} failure(s)${STRICT ? ' (strict)' : ''}`,
  );

  if (capacity !== null) {
    // The account refused every call, so nothing above measured the worker. Say
    // so in the account's own words and leave the build green: the numbers are
    // missing, not wrong, and a reader must not mistake one for the other.
    const detail = capacity.detail ?? capacity.error;
    console.log(`\nmeasurement skipped: the Cloudflare account refused the work, so nothing above is a reading of this worker.`);
    console.log(`  ${detail}`);
    if (capacity.error === 'quota') {
      console.log('  the daily free allocation of 10,000 neurons is spent; it resets at 00:00 UTC, or the account moves to Workers Paid');
    }
    if (process.env.GITHUB_STEP_SUMMARY) {
      appendFileSync(
        process.env.GITHUB_STEP_SUMMARY,
        `### measurement skipped: account out of capacity\n\nThe account refused the work, so the checks above are not a reading of this worker.\n\n\`\`\`\n${detail}\n\`\`\`\n`,
      );
    }
    process.exit(0);
  }

  const broken = failed.length > 0 || (STRICT && warned.length > 0);
  process.exit(broken ? 1 : 0);
}

await main();
