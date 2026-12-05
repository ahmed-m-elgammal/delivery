// Read-only probe, fourth pass: name the script that ran a cron every minute
// until 04:21 UTC on Dec 4 and then disappeared. Audit logs are the only place
// a deleted script can still be named.
const acct = process.env.CLOUDFLARE_ACCOUNT_ID;
const tok = process.env.CLOUDFLARE_API_TOKEN;
const API = 'https://api.cloudflare.com/client/v4';
if (!acct || !tok) {
  console.log('missing CLOUDFLARE_ACCOUNT_ID or CLOUDFLARE_ACCOUNT_TOKEN');
  process.exit(1);
}
const say = (...a) => console.log(...a);

async function rest(path) {
  const r = await fetch(API + path, { headers: { Authorization: `Bearer ${tok}` } });
  return { status: r.status, text: await r.text() };
}

say('## audit log, workers actions, 2026-12-02 to 2026-12-05');
const windows = [
  ['2026-12-02T00:00:00Z', '2026-12-03T00:00:00Z'],
  ['2026-12-03T00:00:00Z', '2026-12-04T00:00:00Z'],
  ['2026-12-04T00:00:00Z', '2026-12-04T08:00:00Z'],
];
for (const [since, before] of windows) {
  const r = await rest(`/accounts/${acct}/audit_logs?since=${since}&before=${before}&per_page=100`);
  say(`AUDIT ${since}..${before} http ${r.status}`);
  let body = null;
  try {
    body = JSON.parse(r.text);
  } catch {
    say(r.text.slice(0, 500));
    continue;
  }
  if (body.errors?.length) {
    say(`errors ${JSON.stringify(body.errors).slice(0, 400)}`);
    continue;
  }
  for (const entry of body.result || []) {
    const resource = entry.resource ?? {};
    if (!/worker/i.test(`${entry.action?.type ?? ''} ${resource.type ?? ''}`)) continue;
    say(
      `LOG ${entry.occured_at ?? entry.when} | ${entry.action?.type} ${entry.action?.result} | actor ${entry.actor?.email ?? entry.actor?.id ?? '?'} | ${resource.type} ${resource.id ?? ''} ${resource.name ?? ''}`,
    );
  }
}

say('\n## any worker script names in the last 500 audit entries');
const r = await rest(`/accounts/${acct}/audit_logs?per_page=100`);
say(`http ${r.status} ${r.text.slice(0, 200)}`);
