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
// It never fails a build. A photo that cannot be read at all is a finding to
// report, not a broken worker, and the proof that gates is prove.mjs.

import { readFileSync } from 'node:fs';
import { request as httpRequest } from 'node:http';
import { request as httpsRequest } from 'node:https';

const args = process.argv.slice(2);
const values = (name) => args.flatMap((value, index) => (value === `--${name}` ? [args[index + 1]] : [])).filter(Boolean);
const WORKER = (values('url')[0] ?? process.env.WORKER_URL ?? '').replace(/\/+$/, '');
const SECRET = values('secret')[0] ?? process.env.INTERNAL_SHARED_SECRET ?? '';
const IMAGES = values('image');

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

for (const image of IMAGES) {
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
}

console.log('\nreport only: this script never fails a build.');
