// Read-only probe: what is spending Workers AI neurons on this account?
// 1. every AI inference, per hour, per model, per error code and request source
// 2. every Worker invocation, per hour, per script
// The token is only used in an Authorization header and is never printed.

const acct = process.env.CLOUDFLARE_ACCOUNT_ID;
const tok = process.env.CLOUDFLARE_API_TOKEN;
const API = 'https://api.cloudflare.com/client/v4';
if (!acct || !tok) {
  console.log('missing CLOUDFLARE_ACCOUNT_ID or CLOUDFLARE_API_TOKEN');
  process.exit(1);
}
const iso = (d) => d.toISOString().replace(/\.\d+Z$/, 'Z');
const NOW = new Date();
const LEQ = iso(NOW);
const AI_GEQ = '2026-12-04T00:00:00Z';
const INV_GEQ = '2026-12-03T00:00:00Z';
const say = (...a) => console.log(...a);
say(`now ${LEQ}`);

async function gql(query) {
  const r = await fetch(API + '/graphql', {
    method: 'POST',
    headers: { Authorization: `Bearer ${tok}`, 'content-type': 'application/json' },
    body: JSON.stringify({ query }),
  });
  const text = await r.text();
  try {
    return JSON.parse(text);
  } catch {
    say(`unparsable: ${text.slice(0, 400)}`);
    return null;
  }
}

async function rows(dataset, body) {
  const j = await gql(`{ viewer { accounts(filter: {accountTag: "${acct}"}) { ${dataset} ${body} } } }`);
  if (j?.errors) {
    say(`### ${dataset} errors: ${JSON.stringify(j.errors).slice(0, 800)}`);
    return [];
  }
  return j?.data?.viewer?.accounts?.[0]?.[dataset] || [];
}

// ---- 1. AI inference: hour x model x errorCode x requestSource ------------
say('\n## ai inference, 2026-12-04 onward');
const ai = await rows(
  'aiInferenceAdaptiveGroups',
  `(limit: 5000, filter: {datetime_geq: "${AI_GEQ}", datetime_leq: "${LEQ}"}, orderBy: [datetimeHour_ASC]) {
     count
     dimensions { datetimeHour modelId errorCode requestSource }
     sum { totalNeurons totalInputTokens totalOutputTokens }
   }`,
);
for (const r of ai) say(`AI ${JSON.stringify({ ...r.dimensions, n: r.count, neurons: r.sum?.totalNeurons, tin: r.sum?.totalInputTokens, tout: r.sum?.totalOutputTokens })}`);

// ---- 2. daily neuron totals ----------------------------------------------
say('\n## neurons per UTC day');
const daily = await rows(
  'aiInferenceAdaptiveGroups',
  `(limit: 500, filter: {datetime_geq: "2026-11-28T00:00:00Z", datetime_leq: "${LEQ}"}, orderBy: [date_ASC]) {
     count
     dimensions { date }
     sum { totalNeurons }
   }`,
);
for (const r of daily) say(`DAY ${r.dimensions.date} calls=${r.count} neurons=${r.sum?.totalNeurons}`);

// ---- 3. worker invocations: hour x script --------------------------------
say('\n## worker invocations, 2026-12-03 onward');
const inv = await rows(
  'workersInvocationsAdaptive',
  `(limit: 5000, filter: {datetime_geq: "${INV_GEQ}", datetime_leq: "${LEQ}"}, orderBy: [datetimeHour_ASC]) {
     dimensions { datetimeHour scriptName }
     sum { requests errors }
   }`,
);
for (const r of inv) say(`INV ${JSON.stringify({ ...r.dimensions, requests: r.sum?.requests, errors: r.sum?.errors })}`);

// ---- 4. invocations by script and response status, whole window ----------
say('\n## invocations by script and status');
const st = await rows(
  'workersInvocationsAdaptive',
  `(limit: 2000, filter: {datetime_geq: "${INV_GEQ}", datetime_leq: "${LEQ}"}) {
     dimensions { scriptName httpResponseStatus eventType }
     sum { requests errors }
   }`,
);
for (const r of st) say(`ST ${JSON.stringify({ ...r.dimensions, requests: r.sum?.requests, errors: r.sum?.errors })}`);
