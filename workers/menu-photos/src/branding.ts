// A vendor's logo and cover: the same private bucket and the same public route
// shape the menu photos use, without the model call.
//
// Nothing is drafted and nothing is published through an approval queue, so this
// route reserves no neurons and asks the menu worker nothing: it stores the
// picture and answers its key. The key is what the dashboard writes to
// vendors.logo_key or vendors.cover_key through set_vendor_branding (0189),
// which is also what refuses a key filed under another vendor.
//
// Two things keep it honest. An upload reserves the account's daily allowance
// before it stores anything (0190), the way /photos reserves the day's neurons:
// a refusal happens before a byte is written. And the owner can read a key back
// (GET /branding/<key>), which is how the dashboard checks the picture is really
// in the bucket before it writes the key to its row, and delete one
// (DELETE /branding/<key>), which is how a replaced or removed picture is
// cleaned up after the row stops pointing at it.
//
// A replaced picture is a new uuid, so a vendor who uploads a new logo gets a
// new address and no cache anywhere serves the old one.

import { identify, supabaseUrl } from './auth.ts';
import { BRAND_KEY_PATTERN, IMAGE_TYPES, LIMITS } from './config.ts';
import { allowedOrigin, fail, json, type Env } from './http.ts';

/** The two slots a vendor has. Anything else is a typo, not a third slot. */
export type BrandingKind = 'logo' | 'cover';

export const BRANDING_KINDS: BrandingKind[] = ['logo', 'cover'];

export function brandingKind(value: string | null): BrandingKind | null {
  return value === 'logo' || value === 'cover' ? value : null;
}

type Reservation =
  | { kind: 'reserved'; used: number; ceiling: number }
  | { kind: 'refused'; used: number; ceiling: number }
  | { kind: 'unavailable' };

/**
 * The account's day, counted by the database on the caller's own token
 * (0190), never checked here and spent later: one statement takes the row lock,
 * so two uploads in the same second cannot both see room. Anything but a clear
 * yes is not a yes, so an unreadable answer fails closed.
 */
async function reserveUpload(env: Env, token: string): Promise<Reservation> {
  const response = await fetch(`${supabaseUrl(env)}/rest/v1/rpc/branding_reserve_upload`, {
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

export async function uploadBranding(
  env: Env,
  request: Request,
  kind: BrandingKind,
): Promise<Response> {
  const caller = await identify(env, request);
  if (!caller.ok) {
    return fail(env, caller.code, caller.status, caller.upstream ? { upstream_status: caller.upstream } : {});
  }

  const type = (request.headers.get('content-type') ?? '').split(';')[0]?.trim().toLowerCase() ?? '';
  const extension = IMAGE_TYPES[type];
  if (!extension) return fail(env, 'unsupported_image_type', 415, { accepted: Object.keys(IMAGE_TYPES) });

  const bytes = await request.arrayBuffer();
  if (bytes.byteLength === 0) return fail(env, 'empty_body', 400);
  if (bytes.byteLength > LIMITS.image_bytes) {
    return fail(env, 'image_too_large', 413, { limit_bytes: LIMITS.image_bytes, bytes: bytes.byteLength });
  }

  // the picture is good enough to store, so the day is asked for before it is
  // stored: a refused upload leaves nothing behind
  const reservation = await reserveUpload(env, caller.token);
  if (reservation.kind === 'unavailable') return fail(env, 'allowance_unavailable', 502);
  if (reservation.kind === 'refused') {
    return fail(env, 'branding_quota', 429, {
      used_uploads: reservation.used,
      ceiling_uploads: reservation.ceiling,
    });
  }

  const key = `brands/${caller.vendorId}/${crypto.randomUUID()}.${extension}`;
  await env.MENU_PHOTOS.put(key, bytes, { httpMetadata: { contentType: type } });
  return json(env, {
    kind,
    key,
    used_uploads: reservation.used,
    ceiling_uploads: reservation.ceiling,
  });
}

/** The key's vendor, or null when the key is not one this worker could write. */
function vendorOf(key: string): string | null {
  return BRAND_KEY_PATTERN.exec(key)?.[1] ?? null;
}

/**
 * The owning vendor reads one of its own pictures back. This is the check the
 * dashboard makes before it writes a key to its row: the worker is the only
 * writer of the bucket, so the worker is the only thing that can say the picture
 * is really there.
 */
export async function readBranding(env: Env, request: Request, key: string): Promise<Response> {
  const vendor = vendorOf(key);
  if (vendor === null) return fail(env, 'not_found', 404);
  const caller = await identify(env, request);
  if (!caller.ok) return fail(env, caller.code, caller.status);
  if (caller.vendorId !== vendor) return fail(env, 'forbidden', 403);
  const object = await env.MENU_PHOTOS.get(key);
  if (!object?.body) return fail(env, 'not_found', 404);
  return new Response(object.body, {
    headers: {
      'content-type': object.httpMetadata?.contentType ?? 'application/octet-stream',
      'cache-control': 'private, no-store',
      'access-control-allow-origin': allowedOrigin(env),
      vary: 'origin',
    },
  });
}

/**
 * The owning vendor removes one of its own pictures, once its row has stopped
 * pointing at it. Best effort by design: the caller ignores a failure, because a
 * leftover object costs storage and nothing else, while a key that was never
 * written is a broken picture on every card.
 */
export async function deleteBranding(env: Env, request: Request, key: string): Promise<Response> {
  const vendor = vendorOf(key);
  if (vendor === null) return fail(env, 'not_found', 404);
  const caller = await identify(env, request);
  if (!caller.ok) return fail(env, caller.code, caller.status);
  if (caller.vendorId !== vendor) return fail(env, 'forbidden', 403);
  await env.MENU_PHOTOS.delete(key);
  return new Response(null, {
    status: 204,
    headers: { 'access-control-allow-origin': allowedOrigin(env), vary: 'origin' },
  });
}
