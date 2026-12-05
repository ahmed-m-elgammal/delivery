// Read-only probe, second pass:
// 1. the exact minute the allowance was exhausted and the last successful call
// 2. who owns the cron invocations that come back with no script name
const acct = process.env.CLOUDFLARE_ACCOUNT_ID;
const tok = process.env.CLOUDFLARE_API_TOKEN;
const API = 'https://api.cloudflare.com/client/v4';
if (!acct || !tok) {
  console.log('missing CLOUDFLARE_ACCOUNT_ID or CLOUDFLARE_API_TOKEN');
  process.exit(1);
}
const say = (...a) => console.log(...a);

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
    say(`### ${dataset} errors: ${JSON.stringify(j.errors).slice(0, 600)}`);
    return [];
  }
  return j?.data?.viewer?.accounts?.[0]?.[dataset] || [];
}

say('## ai inference by minute, 2026-12-04 07:00-09:30Z');
const mins = await rows(
  'aiInferenceAdaptiveGroups',
  `(limit: 5000, filter: {datetime_geq: "2026-12-04T07:00:00Z", datetime_leq: "2026-12-04T09:30:00Z"}, orderBy: [datetimeMinute_ASC]) {
     count
     dimensions { datetimeMinute modelId errorCode }
     sum { totalNeurons totalInputTokens totalOutputTokens }
   }`,
);
for (const r of mins) say(`MIN ${JSON.stringify({ ...r.dimensions, n: r.count, neurons: r.sum?.totalNeurons })}`);

say('\n## cron invocations, by whatever dimensions name a script');
for (const ds of ['workersInvocationsScheduled', 'workersOverviewDataAdaptiveGroups', 'workersInvocationsByOwnerAndScriptGroups']) {
  const j = await gql(`{ __type(name: "${ds}") { fields { name type { kind name ofType { kind name ofType { kind name } } } } } }`);
  const obj = j?.data?.__type;
  if (!obj) {
    say(`### ${ds}: no such type`);
    continue;
  }
  say(`### ${ds} fields ${JSON.stringify(obj.fields.map((f) => f.name))}`);
  const dimField = obj.fields.find((f) => f.name === 'dimensions');
  let dims = [];
  if (dimField) {
    const dt = dimField.type.name || dimField.type.ofType?.name;
    const dj = await gql(`{ __type(name: "${dt}") { fields { name } } }`);
    dims = (dj?.data?.__type?.fields || []).map((f) => f.name);
    say(`### ${ds}.dimensions ${JSON.stringify(dims)}`);
  }
  const pick = dims.filter((d) => /script|owner|tag|version|event/i.test(d));
  if (!pick.length) continue;
  const out = await rows(ds, `(limit: 500, filter: {datetime_geq: "2026-12-04T00:00:00Z"}) { dimensions { ${pick.join(' ')} } sum { requests } }`);
  for (const r of out) say(`CRON ${ds} ${JSON.stringify({ ...r.dimensions, requests: r.sum?.requests })}`);
}

say('\n## invocations by script and event type, 2026-12-03 onward');
const byScript = await rows(
  'workersInvocationsAdaptive',
  `(limit: 500, filter: {datetime_geq: "2026-12-03T00:00:00Z"}) {
     dimensions { scriptName eventType }
     sum { requests errors }
   }`,
);
for (const r of byScript) say(`EV ${JSON.stringify({ ...r.dimensions, requests: r.sum?.requests })}`);
