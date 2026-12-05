// Read-only probe: what is spending Workers AI neurons on this account?
// Prints account scripts, Pages projects, AI gateways, and the Workers AI /
// Workers analytics breakdown by model and by script, per hour.
// The token is only ever used in an Authorization header. It is never printed.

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

async function rest(path) {
  const r = await fetch(API + path, { headers: { Authorization: `Bearer ${tok}` } });
  return { status: r.status, text: await r.text() };
}

async function gqlRaw(query) {
  const r = await fetch(API + '/graphql', {
    method: 'POST',
    headers: { Authorization: `Bearer ${tok}`, 'content-type': 'application/json' },
    body: JSON.stringify({ query }),
  });
  return { status: r.status, text: await r.text() };
}

async function introspect(typeName) {
  const q = `{ __type(name: "${typeName}") { name fields { name type { kind name ofType { kind name ofType { kind name } } } } } }`;
  const r = await gqlRaw(q);
  try {
    const j = JSON.parse(r.text);
    if (j.errors) {
      say(`introspect ${typeName}: ${JSON.stringify(j.errors).slice(0, 300)}`);
      return null;
    }
    return j.data.__type;
  } catch {
    say(`introspect ${typeName}: unparsable ${r.text.slice(0, 300)}`);
    return null;
  }
}

function fieldMap(type) {
  const m = {};
  for (const f of type?.fields || []) {
    const t = f.type;
    m[f.name] = t.name || t.ofType?.name || t.ofType?.ofType?.name || t.kind;
  }
  return m;
}

// ---- 1. every worker script on the account --------------------------------
{
  const r = await rest(`/accounts/${acct}/workers/scripts`);
  say(`\n### workers/scripts http ${r.status}`);
  try {
    const j = JSON.parse(r.text);
    for (const s of j.result || []) {
      say(`script ${s.id} | modified ${s.modified_on} | created ${s.created_on} | usage ${s.usage_model}`);
    }
  } catch {
    say(r.text.slice(0, 2000));
  }
}

// ---- 2. pages projects ----------------------------------------------------
{
  const r = await rest(`/accounts/${acct}/pages/projects`);
  say(`\n### pages/projects http ${r.status}`);
  try {
    const j = JSON.parse(r.text);
    for (const p of j.result || []) say(`pages ${p.name} | created ${p.created_on} | ${p.subdomain}`);
  } catch {
    say(r.text.slice(0, 1500));
  }
}

// ---- 3. ai gateways -------------------------------------------------------
{
  const r = await rest(`/accounts/${acct}/ai-gateway/gateways`);
  say(`\n### ai-gateway/gateways http ${r.status}`);
  say(r.text.slice(0, 1500));
}

// ---- 4. datasets on the account type -------------------------------------
const root = (await introspect('account')) || (await introspect('Account'));
const datasets = (root?.fields || []).map((f) => f.name);
say(`\n### datasets (${datasets.length}): ${datasets.join(', ')}`);
const aiSets = datasets.filter((n) => /ai|infer|neuron/i.test(n));
say(`ai-ish datasets: ${aiSets.join(', ') || 'none'}`);

// ---- 5. a groups dataset, broken down by time and one dimension ----------
async function groupReport(dataset, dimPattern, extraFilter) {
  const t = await introspect(dataset);
  if (!t) return;
  const fm = fieldMap(t);
  say(`\n### ${dataset} fields: ${JSON.stringify(fm)}`);
  let dims = [];
  if (fm.dimensions) {
    const dm = fieldMap(await introspect(fm.dimensions));
    say(`### ${dataset}.dimensions: ${JSON.stringify(dm)}`);
    dims = Object.keys(dm);
  }
  let sums = [];
  if (fm.sum) {
    const sm = fieldMap(await introspect(fm.sum));
    say(`### ${dataset}.sum: ${JSON.stringify(sm)}`);
    sums = Object.keys(sm);
  }
  const timeDim = dims.find((d) => /datetimeHour/i.test(d)) || dims.find((d) => /^datetime/i.test(d)) || dims.find((d) => /^date/i.test(d));
  const other = dims.find((d) => dimPattern.test(d));
  const chosen = [timeDim, other].filter(Boolean);
  const filter = `{${timeDim ? `datetime_geq: "${GEQ}", datetime_leq: "${LEQ}"` : ''}${extraFilter ? `, ${extraFilter}` : ''}}`;
  const build = (withOrder) => `{
  viewer {
    accounts(filter: {accountTag: "${acct}"}) {
      ${dataset}(limit: 2000, filter: ${filter}${withOrder && timeDim ? `, orderBy: [${timeDim}_ASC]` : ''}) {
        count
        ${chosen.length ? `dimensions { ${chosen.join(' ')} }` : ''}
        ${sums.length ? `sum { ${sums.join(' ')} }` : ''}
      }
    }
  }
}`;
  for (const withOrder of [true, false]) {
    const r = await gqlRaw(build(withOrder));
    let j = null;
    try {
      j = JSON.parse(r.text);
    } catch {
      /* keep raw */
    }
    if (j?.errors) {
      say(`### ${dataset} query (orderBy=${withOrder}) errors: ${JSON.stringify(j.errors).slice(0, 600)}`);
      continue;
    }
    const rows = j?.data?.viewer?.accounts?.[0]?.[dataset] || [];
    say(`### ${dataset} rows: ${rows.length} (orderBy=${withOrder})`);
    for (const row of rows.slice(0, 400)) {
      say(`ROW ${JSON.stringify({ ...row.dimensions, count: row.count, ...row.sum })}`);
    }
    return;
  }
}

for (const ds of aiSets.filter((n) => /Groups$/.test(n))) {
  await groupReport(ds, /model|script/i);
}
if (datasets.includes('workersInvocationsAdaptiveGroups')) {
  await groupReport('workersInvocationsAdaptiveGroups', /scriptName/i);
}
if (datasets.includes('workersOverviewRequestsAdaptiveGroups')) {
  await groupReport('workersOverviewRequestsAdaptiveGroups', /scriptName/i);
}
