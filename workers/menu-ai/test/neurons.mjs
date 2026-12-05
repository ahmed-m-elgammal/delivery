// What the account actually spent today, from Cloudflare's own meter.
//
// Calls are not equal-cost: an extraction call carries a photo, a translate call
// carries text, and the two move the neuron count by very different amounts. A
// count of calls therefore cannot say what a run costs, and the daily allowance
// is the thing that decides whether this feature works for real users. So the
// number comes from the account's analytics, not from arithmetic over the log.
//
// Reads the GraphQL response the workflow saved; never fails the build, because
// a token without analytics read should say so rather than hide the run.
import { readFileSync } from 'node:fs';

const path = process.argv[2] ?? '/tmp/neurons.json';
let body;
try {
  body = readFileSync(path, 'utf8');
} catch {
  console.log('NEURONS unreadable: no response file');
  process.exit(0);
}

let data;
try {
  data = JSON.parse(body);
} catch {
  console.log(`NEURONS unreadable: not JSON, first 300 chars: ${body.slice(0, 300)}`);
  process.exit(0);
}

if (data.errors) {
  console.log(`NEURONS query error: ${JSON.stringify(data.errors).slice(0, 800)}`);
  process.exit(0);
}

const accounts = data?.data?.viewer?.accounts ?? [];
const groups = accounts[0]?.aiInferenceAdaptiveGroups ?? [];
let total = 0;
const byModel = new Map();
for (const group of groups) {
  const neurons = group?.sum?.totalNeurons ?? 0;
  total += neurons;
  const model = `${group?.dimensions?.modelId ?? 'unknown'} (${group?.dimensions?.requestSource ?? '?'})`;
  byModel.set(model, (byModel.get(model) ?? 0) + neurons);
}

console.log(`NEURONS today total=${total} rows=${groups.length} of 10000 free`);
for (const [model, neurons] of [...byModel].sort((a, b) => b[1] - a[1])) {
  console.log(`  ${model}: ${neurons}`);
}

// Did production serve anything today? The neurons figure above is account-wide,
// so attributing it to CI rests on this being zero, and that is worth printing
// rather than assuming.
const invocationsPath = process.argv[3];
if (invocationsPath) {
  let invocations;
  try {
    invocations = JSON.parse(readFileSync(invocationsPath, 'utf8'));
  } catch {
    console.log('INVOCATIONS unreadable: no response file');
    process.exit(0);
  }
  if (invocations.errors) {
    console.log(`INVOCATIONS query error: ${JSON.stringify(invocations.errors).slice(0, 800)}`);
    process.exit(0);
  }
  const rows = invocations?.data?.viewer?.accounts?.[0]?.workersInvocationsAdaptive ?? [];
  if (rows.length === 0) console.log('INVOCATIONS today: none recorded for this account');
  for (const row of rows) {
    const name = row?.dimensions?.scriptName ?? 'unknown';
    console.log(`  ${name}: requests=${row?.sum?.requests ?? 0} errors=${row?.sum?.errors ?? 0}`);
  }
}
