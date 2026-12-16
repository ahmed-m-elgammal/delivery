// Who is asking, and which restaurant they are acting for. Both answers come
// from Supabase on the caller's own token, so row level security decides, never
// this worker.
//
// The restaurant is never guessed. A person who works at more than one store
// says which one in the x-vendor-id header, and that id is checked against their
// own vendor_staff rows: an id they are not staff of is refused exactly as a
// stranger is, so the header carries no trust, only a choice. Saying nothing
// while being staff of two is a 400 the dashboard can act on (pick a store),
// not a refusal of the account: it used to be 403 many_vendors, which told a
// real operator they could not upload anything and gave them nothing to click.
//
// A branch is deliberately not part of this: a store's branches share one menu
// and one photo bucket, and no route here writes a branch, so the caller is
// identified by store. The dashboard still picks a branch for the screens that
// need one (see web/src/features/session/data/vendor-session-repository.ts).

import type { Env } from './http.ts';

export type Caller =
  | { ok: true; userId: string; token: string; vendorId: string }
  | {
      ok: false;
      code: 'unauthorized' | 'no_vendor' | 'vendor_required' | 'not_your_vendor' | 'upstream_failed';
      status: number;
      upstream?: number;
    };

/** The store the caller is acting for. Chosen by the dashboard, checked here. */
export const STORE_HEADER = 'x-vendor-id';

// A pasted repo secret can carry a trailing slash or a stray newline; neither may break the call.
export const supabaseUrl = (env: Env): string => env.SUPABASE_URL.trim().replace(/\/+$/, '');

function headers(env: Env, token: string): Record<string, string> {
  return { apikey: env.SUPABASE_ANON_KEY.trim(), authorization: `Bearer ${token}` };
}

export function bearer(request: Request): string {
  const match = /^Bearer\s+(\S+)$/i.exec(request.headers.get('authorization') ?? '');
  return match?.[1] ?? '';
}

let lastUpstream = 0;

async function userIdOf(env: Env, token: string): Promise<string | 'bad' | 'down'> {
  const response = await fetch(`${supabaseUrl(env)}/auth/v1/user`, { headers: headers(env, token) }).catch(() => null);
  if (!response) return 'down';
  lastUpstream = response.status;
  if (response.status === 401 || response.status === 403) return 'bad';
  if (!response.ok) return 'down';
  const body = (await response.json().catch(() => null)) as { id?: unknown } | null;
  return typeof body?.id === 'string' ? body.id : 'bad';
}

/** The vendor ids this user is staff of, read on their own token. */
async function staffVendors(env: Env, token: string, userId: string): Promise<string[] | null> {
  const url = `${supabaseUrl(env)}/rest/v1/vendor_staff?select=vendor_id&user_id=eq.${encodeURIComponent(userId)}`;
  const response = await fetch(url, { headers: headers(env, token) }).catch(() => null);
  if (!response?.ok) return null;
  const rows = (await response.json().catch(() => null)) as Array<{ vendor_id?: unknown }> | null;
  if (!Array.isArray(rows)) return null;
  return [...new Set(rows.map((row) => row.vendor_id).filter((id): id is string => typeof id === 'string'))];
}

export async function identify(env: Env, request: Request): Promise<Caller> {
  const token = bearer(request);
  if (token === '') return { ok: false, code: 'unauthorized', status: 401 };
  const userId = await userIdOf(env, token);
  if (userId === 'bad') return { ok: false, code: 'unauthorized', status: 401, upstream: lastUpstream };
  if (userId === 'down') return { ok: false, code: 'upstream_failed', status: 502 };
  const vendors = await staffVendors(env, token, userId);
  if (vendors === null) return { ok: false, code: 'upstream_failed', status: 502 };
  if (vendors.length === 0) return { ok: false, code: 'no_vendor', status: 403 };

  // What the dashboard says it is acting for. Empty is the older dashboard, or
  // a login that never had to choose.
  const asked = (request.headers.get(STORE_HEADER) ?? '').trim();
  if (asked !== '') {
    // a store they are not staff of is refused the same way a stranger is: the
    // header is a choice among their own stores, never a way to reach another
    if (!vendors.includes(asked)) return { ok: false, code: 'not_your_vendor', status: 403 };
    return { ok: true, userId, token, vendorId: asked };
  }

  const [only] = vendors;
  if (vendors.length > 1 || !only) return { ok: false, code: 'vendor_required', status: 400 };
  return { ok: true, userId, token, vendorId: only };
}

/** An admin reviewing the queue may read any restaurant's photo. */
export async function isAdmin(env: Env, token: string): Promise<boolean> {
  const response = await fetch(`${supabaseUrl(env)}/rest/v1/rpc/is_admin`, {
    method: 'POST',
    headers: { ...headers(env, token), 'content-type': 'application/json' },
    body: '{}',
  }).catch(() => null);
  if (!response?.ok) return false;
  return (await response.json().catch(() => null)) === true;
}
