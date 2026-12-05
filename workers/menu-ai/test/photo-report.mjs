#!/usr/bin/env node
// Reports what the worker makes of a real phone photo of a printed menu.
//
//   node test/photo-report.mjs --url <worker url> --secret <secret> \
//        --image test/fixtures/real/opa-page1.jpg --image test/fixtures/real/opa-page2.jpg
//
// A real photo has no ground truth to compare against, so this prints what came
// back and nothing else: the rows, the printed price text, the piasters, and the
// flag on each row. The comparison against the printed page is a person reading
// the two side by side, which is why the whole table is printed.
//
// By default it never fails a build: a photo that cannot be read at all is a
// finding to report, not a broken worker, and the proof that gates is prove.mjs.
//
// With --truth <opa-truth.json> it also compares each page, in the order the
// images are given, with the prices read by eye from the printed menu, and with
// --strict it exits 1 when a price is wrong and the review screen did not tag the
// row (test/opa-compare.mjs says why that is the one that matters). A page the
// account refused (quota) is not a reading: the gate says it did not run.

import { readFileSync } from 'node:fs';
import { request as httpRequest } from 'node:http';
import { request as httpsRequest } from 'node:https';
import { checkKnown, compareToTruth, describe } from './opa-compare.mjs';

const args = process.argv.slice(2);
const values = (name) => args.flatMap((value, index) => (value === `--${name}` ? [args[index + 1]] : [])).filter(Boolean);
const WORKER = (values('url')[0] ?? process.env.WORKER_URL ?? '').replace(/\/+$/, '');
const SECRET = values('secret')[0] ?? process.env.INTERNAL_SHARED_SECRET ?? '';
const IMAGES = values('image');
const TRUTH = values('truth')[0] ?? '';
const STRICT = args.includes('--strict');
const here = new URL('.', import.meta.url).pathname;
const KNOWN = TRUTH === '' ? [] : JSON.parse(readFileSync(`${here}opa-known-wrong.json`, 'utf8')).known;
const truthPages = TRUTH === '' ? null : JSON.parse(readFileSync(TRUTH, 'utf8')).pages;
let gateFailures = 0;
let staleEntries = 0;
let gateRan = 0;

if (WORKER === '' || IMAGES.length === 0) {
  console.error('usage: node test/photo-report.mjs --url <worker url> [--secret <secret>] --image <path> [--image <path>]');
  process.exit(2);
}

const TIMEOUT_MS = 600_000;

function post(path, headers, body) {
  return new Promise((resolve) => {
    const target = new URL(`${WORKER}${path}`);
    const send = target.protocol === 'https:' ? httpsRequest : httpRequest;
    const request = send(
      target,
      { method: 'POST', headers: { ...headers, 'content-length': Buffer.byteLength(body) }, timeout: TIMEOUT_MS },
      (response) => {
        const chunks = [];
        response.on('data', (chunk) => chunks.push(chunk));
        response.on('end', () => resolve({ status: response.statusCode ?? 0, text: Buffer.concat(chunks).toString('utf8') }));
      },
    );
    request.on('timeout', () => request.destroy(new Error(`no answer in ${Math.round(TIMEOUT_MS / 1000)}s`)));
    request.on('error', (error) => resolve({ status: 0, text: `request failed: ${error.message}` }));
    request.end(body);
  });
}

const money = (piasters) => (piasters === null || piasters === undefined ? 'null' : (piasters / 100).toFixed(2));

for (const [imageIndex, image] of IMAGES.entries()) {
  const bytes = readFileSync(image);
  const started = Date.now();
  const response = await post('/extract', { 'content-type': 'image/jpeg', ...(SECRET === '' ? {} : { 'x-internal-secret': SECRET }) }, bytes);
  const seconds = ((Date.now() - started) / 1000).toFixed(1);

  let draft = null;
  try {
    draft = JSON.parse(response.text);
  } catch {
    draft = null;
  }

  console.log(`\n=== ${image} (${bytes.length} bytes) ===`);
  if (draft === null || !Array.isArray(draft.items)) {
    console.log(`http ${response.status} in ${seconds}s`);
    if (draft && (draft.error === 'quota' || draft.error === 'rate_limit')) {
      console.log(`capacity: ${draft.detail ?? draft.error}`);
      console.log('not a reading of this photo: the account refused the work, so nothing here measures the worker.');
      // Say why the run is red on the run page itself. Without this a reader sees
      // a missing success line and has to infer the cause, and the inference they
      // reach for is usually the code rather than the account's allowance.
      console.log(
        `::error::capacity: the account refused the work (${draft.error}), so the gate could not read this page. `
        + 'This red is the daily neuron allowance, not a defect in the extractor: it clears after the 00:00 UTC reset.',
      );
    } else {
      console.log(response.text.slice(0, 600));
    }
    continue;
  }

  const passes = (draft.chunks ?? []).map((chunk) => `${chunk.chunk}:${chunk.items}${chunk.failed ? `(${chunk.failed})` : ''}`).join(' ');
  console.log(`http ${response.status} in ${seconds}s, passes ${passes || 'none'}, partial ${draft.partial === true}`);
  console.log(`status ${draft.status}, needs manual entry ${draft.needs_manual_entry === true}, message: ${draft.message ?? '-'}`);
  console.log(
    `rows ${draft.counts?.items ?? 0}, sections ${draft.counts?.categories ?? 0}, flagged ${draft.counts?.flagged ?? 0}, unreadable ${draft.counts?.unreadable ?? 0}, needs the other language ${draft.counts?.needs_translation ?? 0}`,
  );
  for (const warning of draft.warnings ?? []) console.log(`warning: ${warning}`);
  for (const chunk of draft.chunks ?? []) {
    console.log(`pass ${chunk.chunk}: items ${chunk.items}${chunk.failed ? ` (${chunk.failed})` : ''} — reply starts: ${JSON.stringify((chunk.sample ?? '').slice(0, 180))}`);
  }

  let section = '';
  for (const item of draft.items ?? []) {
    const name = item.category.ar ?? item.category.en ?? '';
    if (name !== section) {
      section = name;
      console.log(`\n  [${section}]`);
    }
    const variant = item.variants?.[0] ?? {};
    const flags = [item.needs_review ? `review${item.review_reason ? `: ${item.review_reason}` : ''}` : '', item.needs_translation?.length ? `needs ${item.needs_translation.join('+')}` : '']
      .filter(Boolean)
      .join(', ');
    console.log(`  ${item.name.ar ?? item.name.en ?? ''}  |  printed "${variant.price_text ?? ''}"  |  ${money(variant.price)}  |  ${flags}`);
  }
  for (const entry of draft.unreadable ?? []) console.log(`  unreadable: ${entry.text} — ${entry.reason}`);

  const page = truthPages?.[String(imageIndex + 1)];
  if (page !== undefined) {
    const pageKnown = KNOWN.filter((entry) => entry.page === imageIndex + 1);
    const { results, failures, unmatchedRows } = compareToTruth(page, draft.items ?? [], pageKnown);
    gateRan += 1;
    gateFailures += failures.length;
    console.log(`\n  --- against the printed prices (page ${imageIndex + 1}) ---`);
    for (const entry of results) console.log(describe(entry));
    const count = (verdict) => results.filter((entry) => entry.verdict === verdict).length;
    console.log(
      `  exact ${count('EXACT')}, empty ${count('EMPTY')}, wrong and tagged ${count('WRONG-TAGGED')}, known wrong ${count('KNOWN-WRONG')}, wrong and NOT tagged ${failures.length}, missing ${count('MISSING')}, rows with no printed item ${unmatchedRows.length}`,
    );
    const known = checkKnown(pageKnown, results);
    for (const line of known.lines) console.log(line);
    staleEntries += known.stale.length;
  }
}

if (truthPages !== null) {
  // A gate that read no page must not look like a gate that passed. Under
  // --strict every page has to have been read and compared, or the build fails.
  const pagesWanted = IMAGES.length;
  const ranAll = gateRan === pagesWanted;
  const failed = gateFailures > 0;
  const result = failed ? 'fail' : ranAll ? 'pass' : gateRan === 0 ? 'not-run' : 'incomplete';
  const detail = [
    failed ? `${gateFailures} price(s) wrong and not tagged` : '',
    !ranAll ? `read and compared ${gateRan} of ${pagesWanted} page(s), the rest were not read (refused, unreachable or unreadable, see above)` : '',
    staleEntries > 0 ? `${staleEntries} stale known-wrong entr${staleEntries === 1 ? 'y' : 'ies'} (a warning, not a failure)` : '',
  ].filter(Boolean);
  console.log(`\nprice gate: ${result.toUpperCase()}${detail.length ? `: ${detail.join('; ')}` : ''}`);
  // one greppable line, always the same shape, so a run that did not run is findable
  console.log(`PRICE_GATE result=${result} strict=${STRICT ? 'yes' : 'no'} pages_compared=${gateRan}/${pagesWanted} untagged_wrong=${gateFailures} stale_known=${staleEntries}`);
  if (STRICT && result !== 'pass') process.exit(1);
}

console.log(truthPages !== null && STRICT ? '\nstrict: the build failed above if the gate did not pass.' : '\nreport only: this run does not fail the build.');
