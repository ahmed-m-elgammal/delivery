#!/usr/bin/env node
// A measurement entry point, not a feature. It exists to answer one question
// with one number: what does a single model call cost, in neurons.
//
//   node test/measure.mjs --kind extract   --url <preview url> --secret <s> --image test/fixtures/real/opa-page1.jpg
//   node test/measure.mjs --kind translate --url <preview url> --secret <s>
//
// It reads Cloudflare's own meter before the call and after it, and prints the
// difference. Counting calls cannot answer this: the extraction and the
// translation go to the same model through the same binding, so only an isolated
// call, with a reading either side, separates them.
//
// It also prints the discriminator it relies on: an extraction carries
// totalProcessedPixels and a large input token count, a translation carries
// neither. If the translate reading comes back with pixels, the field does not
// separate the two routes and this script says so instead of reporting a split.
//
// Needs CLOUDFLARE_API_TOKEN with Account Analytics read and CLOUDFLARE_ACCOUNT_ID.
import { readFileSync } from 'node:fs';
import { request as httpRequest } from 'node:http';
import { request as httpsRequest } from 'node:https';

const args = process.argv.slice(2);
const value = (name) => {
  const index = args.indexOf(`--${name}`);
  return index === -1 ? '' : (args[index + 1] ?? '');
};
const KIND = value('kind');
const WORKER = (value('url') || process.env.WORKER_URL || '').replace(/\/+$/, '');
const SECRET = value('secret') || process.env.INTERNAL_SHARED_SECRET || '';
const IMAGE = value('image');
const POLL_SECONDS = Number(value('poll-seconds') || 30);
const BUDGET_SECONDS = Number(value('wait-seconds') || 900);
const TOKEN = process.env.CLOUDFLARE_API_TOKEN ?? '';
const ACCOUNT = process.env.CLOUDFLARE_ACCOUNT_ID ?? '';
const TIMEOUT_MS = 600_000;

if (!['extract', 'translate'].includes(KIND) || WORKER === '' || TOKEN === '' || ACCOUNT === '') {
  console.error('usage: CLOUDFLARE_API_TOKEN=... CLOUDFLARE_ACCOUNT_ID=... node test/measure.mjs --kind extract|translate --url <worker url> [--secret <s>] [--image <path>]');
  process.exit(2);
}

// A meter query that never answers must fail the run, not hang it: fetch has no
// timeout of its own, and a hung measurement holds the queue that every deploy
// waits in. This is a preventative bound, not evidence a prior query hung.
const METER_TIMEOUT_MS = 30_000;

async function graphql(query) {
  let response;
  try {
    response = await fetch('https://api.cloudflare.com/client/v4/graphql', {
      method: 'POST',
      headers: { authorization: `Bearer ${TOKEN}`, 'content-type': 'application/json' },
      body: JSON.stringify({ query }),
      signal: AbortSignal.timeout(METER_TIMEOUT_MS),
    });
  } catch (error) {
    throw new Error(`the meter did not answer in ${METER_TIMEOUT_MS / 1000}s: ${String(error)}`);
  }
  const body = await response.json();
  if (body.errors) throw new Error(JSON.stringify(body.errors).slice(0, 400));
  return body.data.viewer.accounts[0];
}

/** Today's totals, account-wide, plus the per-script request counts. */
async function reading(label) {
  const day = new Date().toISOString().slice(0, 10);
  const account = await graphql(`query { viewer { accounts(filter: {accountTag: "${ACCOUNT}"}) {
    aiInferenceAdaptiveGroups(limit: 100, filter: {date_geq: "${day}", date_leq: "${day}"}) {
      count sum { totalNeurons totalInputTokens totalOutputTokens totalProcessedPixels } dimensions { modelId requestSource } } } } }`);
  const invocations = await graphql(`query { viewer { accounts(filter: {accountTag: "${ACCOUNT}"}) {
    workersInvocationsAdaptive(limit: 100, filter: {date_geq: "${day}", date_leq: "${day}"}) {
      sum { requests } dimensions { scriptName } } } } }`);

  let neurons = 0;
  let inputTokens = 0;
  let outputTokens = 0;
  let pixels = 0;
  for (const row of account.aiInferenceAdaptiveGroups ?? []) {
    neurons += row.sum?.totalNeurons ?? 0;
    inputTokens += row.sum?.totalInputTokens ?? 0;
    outputTokens += row.sum?.totalOutputTokens ?? 0;
    pixels += row.sum?.totalProcessedPixels ?? 0;
  }
  const requests = {};
  for (const row of invocations.workersInvocationsAdaptive ?? []) {
    requests[row.dimensions?.scriptName ?? 'unknown'] = row.sum?.requests ?? 0;
  }
  const totalRequests = Object.values(requests).reduce((sum, n) => sum + n, 0);
  const readingValue = { neurons, inputTokens, outputTokens, pixels, totalRequests, requests };
  console.log(`\nreading ${label}: neurons=${neurons.toFixed(3)} input_tokens=${inputTokens} output_tokens=${outputTokens} pixels=${pixels} requests=${totalRequests}`);
  return readingValue;
}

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
    request.on('error', (error) => resolve({ status: 0, text: String(error) }));
    request.end(body);
  });
}

const before = await reading('A');
const started = Date.now();
const waitStarted = Date.now();
const secretHeader = SECRET === '' ? {} : { 'x-internal-secret': SECRET };
const response = KIND === 'extract'
  ? await post('/extract', { 'content-type': 'image/jpeg', ...secretHeader }, readFileSync(IMAGE))
  : await post('/translate', { 'content-type': 'application/json', ...secretHeader }, JSON.stringify({ text: 'شاورما فراخ' }));
const seconds = ((Date.now() - started) / 1000).toFixed(1);
console.log(`call: kind=${KIND} http=${response.status} in ${seconds}s, ${response.text.length} bytes back`);
if (response.status !== 200) console.log(`  refused: ${response.text.slice(0, 300)}`);
// The meter is not live. A real 200 call moved nothing in the two readings taken
// twelve seconds apart on the first measurement run, so wait for the counters to
// move rather than reading them immediately and calling the silence a zero.
let after = await reading('B');
let polls = 0;
while (
  after.neurons === before.neurons
  && after.totalRequests === before.totalRequests
  && (Date.now() - waitStarted) / 1000 < BUDGET_SECONDS
) {
  polls += 1;
  await new Promise((resolve) => setTimeout(resolve, POLL_SECONDS * 1000));
  after = await reading(`poll ${polls} at +${Math.round((Date.now() - waitStarted) / 1000)}s`);
}
if (after.neurons === before.neurons && after.totalRequests === before.totalRequests) {
  console.log(`the meter did not move within ${BUDGET_SECONDS}s of the call, so this is not a measurement yet`);
  console.log('::warning::the meter has not caught up; nothing here is a reading of the call');
  process.exit(1);
}

const delta = {
  neurons: after.neurons - before.neurons,
  inputTokens: after.inputTokens - before.inputTokens,
  outputTokens: after.outputTokens - before.outputTokens,
  pixels: after.pixels - before.pixels,
  requests: after.totalRequests - before.totalRequests,
};
console.log(`\nDELTA kind=${KIND} neurons=${delta.neurons.toFixed(3)} input_tokens=${delta.inputTokens} output_tokens=${delta.outputTokens} pixels=${delta.pixels} requests=${delta.requests}`);

if (response.status !== 200) {
  // Red on purpose. A refused call is not a measurement, and a green run here
  // once read as "the quota cleared" when it meant the opposite: nothing was
  // measured at all. The run page should say that in its colour, not only in a
  // line someone has to read.
  console.log('::error::not a measurement: the call was refused, so the delta is whatever else moved the account');
  process.exit(1);
}
if (delta.requests !== 1) {
  console.log(`contaminated: ${delta.requests} requests landed between the readings, not one. Report this as a range, not a point.`);
}
if (KIND === 'extract' && delta.pixels === 0) {
  console.log('the discriminator failed: an extraction showed no processed pixels, so pixels cannot separate the routes');
}
if (KIND === 'translate' && delta.pixels !== 0) {
  console.log('the discriminator failed: a translation showed processed pixels, so pixels cannot separate the routes');
}
if (KIND === 'translate' && delta.pixels === 0) {
  console.log('the discriminator holds: the translation carried no processed pixels');
}
