// Who is asking, and which restaurant they work for. Both answers come from
// Supabase on the caller's own token, so row level security decides, never this
// worker. A caller on two restaurants is refused: the photo is never filed under
// a guess (same rule as the spreadsheet import).

import type { Env } from './http.ts';

export type Caller =
  | { ok: true; userId: string; token: string; vendorId: string }
  | { ok: false; code: 'unauthorized' | 'no_vendor' | 'many_vendors' | 'upstream_failed'; status: number; upstream?: number };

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
  const [vendorId] = vendors;
  if (!vendorId) return { ok: false, code: 'no_vendor', status: 403 };
  if (vendors.length > 1) return { ok: false, code: 'many_vendors', status: 403 };
  return { ok: true, userId, token, vendorId };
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
