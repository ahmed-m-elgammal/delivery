// Read-only probe, fifth pass: every audit-log entry between Dec 2 and Dec 4
// 08:00 UTC, so a deleted Worker that ran a cron every minute can be named.
const acct = process.env.CLOUDFLARE_ACCOUNT_ID;
const tok = process.env.CLOUDFLARE_API_TOKEN;
const API = 'https://api.cloudflare.com/client/v4';
const say = (...a) => console.log(...a);

async function rest(path) {
  const r = await fetch(API + path, { headers: { Authorization: `Bearer ${tok}` } });
  return { status: r.status, text: await r.text() };
}

for (const [since, before] of [
  ['2026-12-02T00:00:00Z', '2026-12-03T00:00:00Z'],
  ['2026-12-03T00:00:00Z', '2026-12-04T00:00:00Z'],
  ['2026-12-04T00:00:00Z', '2026-12-04T08:00:00Z'],
]) {
  const r = await rest(`/accounts/${acct}/audit_logs?since=${since}&before=${before}&per_page=100`);
  let body = null;
  try {
    body = JSON.parse(r.text);
  } catch {
    say(`AUDIT ${since} http ${r.status} unparsable`);
    continue;
  }
  const entries = body.result || [];
  say(`AUDIT ${since}..${before} http ${r.status} entries=${entries.length} total=${body.result_info?.count ?? '?'}`);
  for (const e of entries) {
    const info = String(e.action?.info ?? '').replace(/\s+/g, ' ').slice(0, 90);
    say(`LOG ${e.occured_at ?? e.when ?? '?'} | ${e.action?.type} ${e.action?.result} | ${e.resource?.type} ${e.resource?.id ?? ''} | ${e.actor?.type ?? ''} ${e.actor?.email ?? e.actor?.id ?? ''} | ${info}`);
  }
}
