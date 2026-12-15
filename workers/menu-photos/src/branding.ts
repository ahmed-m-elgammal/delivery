// A vendor's logo and cover: the same private bucket and the same public route
// shape the menu photos use, without the model call.
//
// Nothing is drafted and nothing is published through an approval queue, so this
// route reserves no neurons and asks the menu worker nothing: it stores the
// picture and answers its key. The key is what the dashboard writes to
// vendors.logo_key or vendors.cover_key through set_vendor_branding (0189),
// which is also what refuses a key filed under another vendor.
//
// A replaced picture is a new uuid, so a vendor who uploads a new logo gets a
// new address and no cache anywhere serves the old one.

import { identify } from './auth.ts';
import { IMAGE_TYPES, LIMITS } from './config.ts';
import { fail, json, type Env } from './http.ts';

/** The two slots a vendor has. Anything else is a typo, not a third slot. */
export type BrandingKind = 'logo' | 'cover';

export const BRANDING_KINDS: BrandingKind[] = ['logo', 'cover'];

export function brandingKind(value: string | null): BrandingKind | null {
  return value === 'logo' || value === 'cover' ? value : null;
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

  const key = `brands/${caller.vendorId}/${crypto.randomUUID()}.${extension}`;
  await env.MENU_PHOTOS.put(key, bytes, { httpMetadata: { contentType: type } });
  return json(env, { kind, key });
}
