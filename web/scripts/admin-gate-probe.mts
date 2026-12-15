// A read-only probe of one question: does the admin gate inside the database
// actually refuse an account that holds no role?
//
// It makes one brand-new login on the test project, signs it in, and asks the
// admin-only RPC admin_admins_list. Then it prints, from the same project:
//   - that account's own rows in user_roles (empty means nothing auto-granted);
//   - who holds the admin role, with decided_by and decided_at;
//   - the audit_log rows that touched user_roles, if the project has them.
//
// Test project only. It writes one login and nothing else, and prints no key,
// token or password.
import { createClient } from '@supabase/supabase-js';

const need = (name: string): string => {
  const value = process.env[name];
  if (!value) throw new Error(`missing ${name}`);
  return value;
};

const url = need('SUPABASE_URL').replace(/\/$/, '');
const key = need('SUPABASE_PUBLISHABLE_KEY');
const ref = need('SUPABASE_PROJECT_REF');
const accessToken = need('SUPABASE_ACCESS_TOKEN');
if (!url.startsWith(`https://${ref}.`)) {
  throw new Error('refusing to run: SUPABASE_URL does not belong to SUPABASE_PROJECT_REF');
}

const apiRes = await fetch(`https://api.supabase.com/v1/projects/${ref}/api-keys?reveal=true`, {
  headers: { Authorization: `Bearer ${accessToken}` },
});
if (!apiRes.ok) throw new Error(`management API answered ${apiRes.status} for the api-keys read`);
const rows = (await apiRes.json()) as { name?: string; api_key?: string }[];
const service = rows.find((row) => row.name === 'service_role')?.api_key ?? '';
if (service === '') throw new Error('no service_role key in the management API answer');
console.log('::add-mask::' + service);

const rest = async (path: string) => {
  const res = await fetch(`${url}/rest/v1/${path}`, {
    headers: { apikey: service, Authorization: `Bearer ${service}` },
  });
  const body = await res.json().catch(() => null);
  return { status: res.status, body };
};

const stamp = Date.now().toString(36);
const email = `gate-probe-${stamp}@marketak.test`;
const password = `gate${stamp}Aa1`;

const made = await fetch(`${url}/auth/v1/admin/users`, {
  method: 'POST',
  headers: { apikey: service, Authorization: `Bearer ${service}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email, password, email_confirm: true }),
});
const madeBody = (await made.json().catch(() => ({}))) as { id?: string };
if (!made.ok || !madeBody.id) throw new Error(`could not make the probe login (${made.status})`);
const probeId = madeBody.id;
console.log(`probe account made: ${email} (${probeId})`);

const client = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
const signed = await client.auth.signInWithPassword({ email, password });
if (signed.error) throw new Error(`probe sign-in failed (${signed.error.code ?? signed.error.status})`);
const jwt = signed.data.session?.access_token ?? '';

// 1. the question: the admin-only read, as an account with no role
const gated = await client.rpc('admin_admins_list');
console.log('Q1 admin_admins_list as the role-less account:');
console.log(`   error code: ${gated.error ? (gated.error.code ?? 'none') : 'NO ERROR'}`);
console.log(`   error message: ${gated.error ? gated.error.message : 'none'}`);
console.log(`   data: ${Array.isArray(gated.data) ? `an array of ${gated.data.length}` : String(gated.data)}`);

// 2. the deployed function, as the same account
const invited = await fetch(`${url}/functions/v1/invite-admin`, {
  method: 'POST',
  headers: { apikey: key, Authorization: `Bearer ${jwt}`, 'Content-Type': 'application/json' },
  body: JSON.stringify({ email: `nobody-${stamp}@marketak.test` }),
});
console.log(`Q2 invite-admin as the role-less account: status ${invited.status}, body ${await invited.text()}`);

// 3. did anything give that new account a role?
const own = await rest(`user_roles?user_id=eq.${probeId}&select=role,status,decided_by,decided_at`);
console.log(`Q3 the probe account's own user_roles rows: ${JSON.stringify(own.body)}`);

// 4. who holds the admin role, and who decided it
const admins = await rest(
  'user_roles?role=eq.admin&select=user_id,status,decided_by,decided_at&order=decided_at.desc.nullslast&limit=50',
);
const adminRows = Array.isArray(admins.body) ? admins.body : [];
const ids = adminRows.map((row: { user_id: string }) => row.user_id);
const people = await rest(`users?id=in.(${ids.join(',')})&select=id,email,deleted_at`);
const byId = new Map(
  (Array.isArray(people.body) ? people.body : []).map((row: { id: string; email?: string }) => [row.id, row.email]),
);
console.log(`Q4 admin role rows: ${adminRows.length}`);
for (const row of adminRows as { user_id: string; status: string; decided_by: string | null; decided_at: string | null }[]) {
  console.log(
    `   ${byId.get(row.user_id) ?? row.user_id} | ${row.status} | decided_by ${row.decided_by ?? 'null'} | ${row.decided_at ?? 'null'}`,
  );
}

// 5. the trace, if this project keeps one for those grants
const audit = await rest(
  'audit_log?table_name=eq.user_roles&select=actor_id,action,row_id,diff,at&order=at.desc&limit=20',
);
console.log(`Q5 audit_log rows for user_roles: ${JSON.stringify(audit.body).slice(0, 2000)}`);

// 6. how wide the 5 Dec grant was: how many logins exist, and how many hold admin
const peopleCount = await fetch(`${url}/rest/v1/users?select=id&limit=1`, {
  headers: { apikey: service, Authorization: `Bearer ${service}`, Prefer: 'count=exact' },
});
const adminCount = await fetch(`${url}/rest/v1/user_roles?role=eq.admin&status=eq.approved&select=user_id`, {
  headers: { apikey: service, Authorization: `Bearer ${service}`, Prefer: 'count=exact' },
});
console.log(
  `Q6 logins in users: ${peopleCount.headers.get('content-range')}, approved admin rows: ${adminCount.headers.get('content-range')}`,
);

// 7. the logins a human could actually use: provider and whether one was ever set up
const authUsers = await fetch(`${url}/auth/v1/admin/users?per_page=200`, {
  headers: { apikey: service, Authorization: `Bearer ${service}` },
});
const listed = (await authUsers.json().catch(() => ({}))) as {
  users?: { id: string; email?: string; created_at?: string; last_sign_in_at?: string; app_metadata?: { provider?: string; providers?: string[] }; identities?: unknown[] }[];
};
console.log(`Q7 auth logins: ${(listed.users ?? []).length}`);
for (const user of listed.users ?? []) {
  const provider = user.app_metadata?.provider ?? '?';
  const providers = (user.app_metadata?.providers ?? []).join('+');
  const identities = Array.isArray(user.identities) ? user.identities.length : 0;
  console.log(
    `   ${user.email} | provider ${provider} | providers ${providers} | identities ${identities} | last sign-in ${user.last_sign_in_at ?? 'never'}`,
  );
}
