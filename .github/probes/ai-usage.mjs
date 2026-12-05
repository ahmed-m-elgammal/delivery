// Read-only probe, third pass: name the script behind the cron invocations.
// 1. the cron schedules on each of the account's workers
// 2. the scheduled-invocation dataset, resolved by its real type name
// 3. every dimension that might name the owner of a cron invocation
const acct = process.env.CLOUDFLARE_ACCOUNT_ID;
const tok = process.env.CLOUDFLARE_API_TOKEN;
const API = 'https://api.cloudflare.com/client/v4';
if (!acct || !tok) {
  console.log('missing CLOUDFLARE_ACCOUNT_ID or CLOUDFLARE_API_TOKEN');
  process.exit(1);
}
const say = (...a) => console.log(...a);

async function rest(path) {
  const r = await fetch(API + path, { headers: { Authorization: `Bearer ${tok}` } });
  return { status: r.status, text: await r.text() };
}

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
    say(`unparsable: ${text.slice(0, 300)}`);
    return null;
  }
}

function typeName(t) {
  let cur = t;
  while (cur) {
    if (cur.name) return cur.name;
    cur = cur.ofType;
  }
  return 'unknown';
}

say('## cron schedules on each worker');
const list = await rest(`/accounts/${acct}/workers/scripts`);
let names = [];
try {
  names = (JSON.parse(list.text).result || []).map((s) => s.id);
} catch {
  say(list.text.slice(0, 500));
}
for (const name of names) {
  const r = await rest(`/accounts/${acct}/workers/scripts/${name}/schedules`);
  say(`SCHEDULE ${name} http ${r.status} ${r.text.slice(0, 400)}`);
}

say('\n## datasets that mention scheduled or cron');
const rootJ = await gql(`{ __type(name: "account") { fields { name type { kind name ofType { kind name ofType { kind name } } } } } }`);
const rootFields = new Map((rootJ?.data?.__type?.fields || []).map((f) => [f.name, typeName(f.type)]));
for (const [field, type] of rootFields) {
  if (/scheduled|cron/i.test(field)) say(`FIELD ${field} type ${type}`);
}

const scheduledField = [...rootFields].find(([field]) => /scheduled/i.test(field));
const scheduledType = scheduledField?.[1];
const scheduledName = scheduledField?.[0];
if (scheduledType) {
  const objJ = await gql(`{ __type(name: "${scheduledType}") { fields { name type { kind name ofType { kind name ofType { kind name } } } } } }`);
  const fields = objJ?.data?.__type?.fields || [];
  say(`### ${scheduledType} fields ${JSON.stringify(fields.map((f) => f.name))}`);
  const dimField = fields.find((f) => f.name === 'dimensions');
  if (dimField) {
    const dt = typeName(dimField.type);
    const dj = await gql(`{ __type(name: "${dt}") { fields { name } } }`);
    const dims = (dj?.data?.__type?.fields || []).map((f) => f.name);
    say(`### dimensions ${JSON.stringify(dims)}`);
    const pick = dims.filter((d) => /script|owner|tag|version|event|namespace|environment|preview/i.test(d));
    const timeDim = dims.find((d) => /datetimeHour/i.test(d));
    const j = await gql(`{ viewer { accounts(filter: {accountTag: "${acct}"}) { ${scheduledName}(limit: 200) { dimensions { ${[...new Set([...(pick.length ? pick : []), ...(timeDim ? [timeDim] : [])])].join(' ')} } sum { requests } } } } }`);
    const rows = j?.data?.viewer?.accounts?.[0]?.[scheduledName] || [];
    if (j?.errors) say(`### scheduled query errors ${JSON.stringify(j.errors).slice(0, 400)}`);
    for (const r of rows) say(`SCHEDULED ${JSON.stringify({ ...r.dimensions, requests: r.sum?.requests })}`);
  }
}

say('\n## cron invocations by every naming dimension');
const j = await gql(`{
  viewer {
    accounts(filter: {accountTag: "${acct}"}) {
      workersInvocationsAdaptive(
        limit: 200
        filter: {datetime_geq: "2026-12-03T00:00:00Z", eventType: "cron"}
      ) {
        dimensions { scriptName scriptTag scriptVersion dispatchNamespaceName environmentName isPreview previewSlug usageModel datetimeHour }
        sum { requests }
      }
    }
  }
}`);
if (j?.errors) say(`errors ${JSON.stringify(j.errors).slice(0, 500)}`);
for (const r of j?.data?.viewer?.accounts?.[0]?.workersInvocationsAdaptive || []) {
  say(`CRONROW ${JSON.stringify({ ...r.dimensions, requests: r.sum?.requests })}`);
}
