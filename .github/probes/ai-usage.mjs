// Read-only probe: what is spending Workers AI neurons on this account?
// Prints the Workers AI inference breakdown by model and by script, per hour,
// over the last four days. The token is only used in an Authorization header
// and is never printed.

const acct = process.env.CLOUDFLARE_ACCOUNT_ID;
const tok = process.env.CLOUDFLARE_API_TOKEN;
const API = 'https://api.cloudflare.com/client/v4';
if (!acct || !tok) {
  console.log('missing CLOUDFLARE_ACCOUNT_ID or CLOUDFLARE_API_TOKEN');
  process.exit(1);
}
const NOW = new Date();
const FROM = new Date(NOW.getTime() - 4 * 24 * 3600 * 1000);
const iso = (d) => d.toISOString().replace(/\.\d+Z$/, 'Z');
const GEQ = iso(FROM);
const LEQ = iso(NOW);
const say = (...a) => console.log(...a);
say(`window ${GEQ} .. ${LEQ} (UTC)`);

async function gqlRaw(query) {
  const r = await fetch(API + '/graphql', {
    method: 'POST',
    headers: { Authorization: `Bearer ${tok}`, 'content-type': 'application/json' },
    body: JSON.stringify({ query }),
  });
  return { status: r.status, text: await r.text() };
}

function typeName(t) {
  let cur = t;
  while (cur) {
    if (cur.name) return cur.name;
    cur = cur.ofType;
  }
  return 'unknown';
}

async function introspect(name) {
  const q = `{ __type(name: "${name}") { name fields { name type { kind name ofType { kind name ofType { kind name ofType { kind name } } } } } } }`;
  const r = await gqlRaw(q);
  try {
    const j = JSON.parse(r.text);
    if (j.errors) return null;
    return j.data.__type;
  } catch {
    return null;
  }
}

const root = (await introspect('account')) || (await introspect('Account'));
const rootFields = new Map((root?.fields || []).map((f) => [f.name, typeName(f.type)]));
say(`\n### account datasets ${rootFields.size}`);

// ---- report one groups dataset -------------------------------------------
async function report(dataset, dimPattern) {
  const objType = rootFields.get(dataset) || dataset;
  const obj = await introspect(objType);
  if (!obj) {
    say(`\n### ${dataset}: no schema at type ${objType}`);
    return;
  }
  const fields = new Map((obj.fields || []).map((f) => [f.name, typeName(f.type)]));
  say(`\n### ${dataset} type=${objType} fields=${JSON.stringify([...fields.keys()])}`);
  let dims = [];
  if (fields.get('dimensions')) {
    const dt = await introspect(fields.get('dimensions'));
    dims = (dt?.fields || []).map((f) => f.name);
    say(`### ${dataset}.dimensions = ${JSON.stringify(dims)}`);
  }
  let sums = [];
  if (fields.get('sum')) {
    const st = await introspect(fields.get('sum'));
    sums = (st?.fields || []).map((f) => f.name);
    say(`### ${dataset}.sum = ${JSON.stringify(sums)}`);
  }
  const timeDim = dims.find((d) => /datetimeHour/i.test(d)) || dims.find((d) => /^datetime/i.test(d)) || dims.find((d) => /^date/i.test(d));
  const other = dims.find((d) => dimPattern.test(d));
  const chosen = [timeDim, other].filter(Boolean);
  const q = `{
  viewer {
    accounts(filter: {accountTag: "${acct}"}) {
      ${dataset}(limit: 2000, filter: {${timeDim ? `datetime_geq: "${GEQ}", datetime_leq: "${LEQ}"` : 'x: 1'}}${timeDim ? `, orderBy: [${timeDim}_ASC]` : ''}) {
        count
        ${chosen.length ? `dimensions { ${chosen.join(' ')} }` : ''}
        ${sums.length ? `sum { ${sums.join(' ')} }` : ''}
      }
    }
  }
}`;
  const r = await gqlRaw(q);
  let j = null;
  try {
    j = JSON.parse(r.text);
  } catch {
    /* raw below */
  }
  if (j?.errors) {
    say(`### ${dataset} query errors: ${JSON.stringify(j.errors).slice(0, 900)}`);
    return;
  }
  const rows = j?.data?.viewer?.accounts?.[0]?.[dataset] || [];
  say(`### ${dataset} rows=${rows.length}`);
  for (const row of rows.slice(0, 500)) say(`ROW ${JSON.stringify({ ...row.dimensions, count: row.count, ...row.sum })}`);
}

await report('aiInferenceAdaptiveGroups', /model/i);
await report('workersInvocationsAdaptive', /scriptName/i);
await report('workersInvocationsByOwnerAndScriptGroups', /script/i);
