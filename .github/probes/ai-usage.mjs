// Read-only probe: the current state of the Workers AI allowance.
// Plan and billing, today's usage, anything else calling AI, and one minimal
// live call so the answer is "right now" rather than "as of the last log".
// It changes no setting. The token is only ever in an Authorization header.
const acct = process.env.CLOUDFLARE_ACCOUNT_ID;
const tok = process.env.CLOUDFLARE_API_TOKEN;
const API = 'https://api.cloudflare.com/client/v4';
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

say(`now ${new Date().toISOString()}`);

say('\n## account');
{
  const r = await rest(`/accounts/${acct}`);
  say(`http ${r.status}`);
  try {
    const j = JSON.parse(r.text);
    const a = j.result ?? {};
    say(`ACCOUNT name=${a.name} type=${a.type} created=${a.created_on}`);
    say(`ACCOUNT settings=${JSON.stringify(a.settings ?? {})}`);
    say(`ACCOUNT managed_by=${JSON.stringify(a.managed_by ?? null)}`);
  } catch {
    say(r.text.slice(0, 400));
  }
}

say('\n## subscriptions (the plan)');
{
  const r = await rest(`/accounts/${acct}/subscriptions`);
  say(`http ${r.status}`);
  try {
    const j = JSON.parse(r.text);
    if (j.errors?.length) say(`errors ${JSON.stringify(j.errors).slice(0, 300)}`);
    for (const s of j.result || []) {
      say(`SUB ${s.rate_plan?.id ?? '?'} | ${s.rate_plan?.public_name ?? ''} | state ${s.state} | price ${s.price} | currency ${s.currency} | period ${s.current_period_start ?? ''}..${s.current_period_end ?? ''}`);
    }
  } catch {
    say(r.text.slice(0, 400));
  }
}

say('\n## billing profile and any spend limit');
for (const path of [`/accounts/${acct}/billing/profile`, `/accounts/${acct}/billing/usage`, `/accounts/${acct}/available_plans`, `/accounts/${acct}/spend-policies`, `/accounts/${acct}/workers/subdomain`]) {
  const r = await rest(path);
  say(`BILLING ${path} http ${r.status} ${r.text.slice(0, 300)}`);
}

say('\n## today and yesterday, neurons and errors');
const j = await gql(`{
  viewer {
    accounts(filter: {accountTag: "${acct}"}) {
      aiInferenceAdaptiveGroups(limit: 500, filter: {datetime_geq: "2026-12-04T00:00:00Z"}) {
        count
        dimensions { date modelId errorCode requestSource }
        sum { totalNeurons totalInputTokens totalOutputTokens }
      }
    }
  }
}`);
if (j?.errors) say(`errors ${JSON.stringify(j.errors).slice(0, 400)}`);
const rows = j?.data?.viewer?.accounts?.[0]?.aiInferenceAdaptiveGroups || [];
for (const r of rows) {
  say(`AI ${JSON.stringify({ ...r.dimensions, n: r.count, neurons: r.sum?.totalNeurons, tin: r.sum?.totalInputTokens, tout: r.sum?.totalOutputTokens })}`);
}

say('\n## one minimal live call, to see the refusal right now');
{
  const started = Date.now();
  const r = await fetch(`${API}/accounts/${acct}/ai/run/@cf/mistralai/mistral-small-3.1-24b-instruct`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${tok}`, 'content-type': 'application/json' },
    body: JSON.stringify({ messages: [{ role: 'user', content: 'say ok' }], max_tokens: 3 }),
  });
  const text = await r.text();
  say(`LIVE http ${r.status} in ${Date.now() - started}ms cf-ai-req-id ${r.headers.get('cf-ai-req-id') ?? '-'}`);
  say(`LIVE body ${text.slice(0, 400)}`);
}
