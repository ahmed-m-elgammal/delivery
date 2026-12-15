// One account's daily upload allowance, for the routes that write objects into
// the bucket without spending a neuron.
//
// The count lives in the database and is taken on the caller's own token, in one
// statement that holds the row lock, so two uploads in the same second cannot
// both see room. Anything but a clear yes is not a yes, so an unreadable answer
// fails closed: a gate that refuses after the bytes are stored is not a gate.
//
// Two tables, not one: /branding counts its day in branding_uploads (0190) and
// the per-item photo route counts its own in item_photo_uploads (0193). A vendor
// photographing a whole menu sets far more than the ten pictures a logo and a
// cover need, and must not spend the branding allowance to do it.

import { supabaseUrl } from './auth.ts';
import type { Env } from './http.ts';

export type Reservation =
  | { kind: 'reserved'; used: number; ceiling: number }
  | { kind: 'refused'; used: number; ceiling: number }
  | { kind: 'unavailable' };

/** The reserve functions a route may count its day in, by their SQL name. */
export type AllowanceRpc = 'branding_reserve_upload' | 'item_photo_reserve_upload';

export async function reserveUpload(
  env: Env,
  token: string,
  rpc: AllowanceRpc,
): Promise<Reservation> {
  const response = await fetch(`${supabaseUrl(env)}/rest/v1/rpc/${rpc}`, {
    method: 'POST',
    headers: {
      apikey: env.SUPABASE_ANON_KEY.trim(),
      authorization: `Bearer ${token}`,
      'content-type': 'application/json',
    },
    body: '{}',
  }).catch(() => null);
  if (!response?.ok) return { kind: 'unavailable' };
  const body = (await response.json().catch(() => null)) as {
    allowed?: unknown;
    used?: unknown;
    ceiling?: unknown;
  } | null;
  if (!body || typeof body.allowed !== 'boolean') return { kind: 'unavailable' };
  const used = typeof body.used === 'number' ? body.used : 0;
  const ceiling = typeof body.ceiling === 'number' ? body.ceiling : 0;
  return body.allowed ? { kind: 'reserved', used, ceiling } : { kind: 'refused', used, ceiling };
}
