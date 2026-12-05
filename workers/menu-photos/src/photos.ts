// Upload a menu photo (stored in R2, then read by the menu worker) and read a
// stored photo back for the vendor who owns it or an admin.

import { identify, isAdmin, bearer } from './auth.ts';
import { IMAGE_TYPES, KEY_PATTERN, LIMITS } from './config.ts';
import { extractDraft } from './extract.ts';
import { allowedOrigin, fail, json, type Env } from './http.ts';

export async function upload(env: Env, request: Request): Promise<Response> {
  const caller = await identify(env, request);
  if (!caller.ok) return fail(env, caller.code, caller.status, caller.upstream ? { upstream_status: caller.upstream } : {});

  const type = (request.headers.get('content-type') ?? '').split(';')[0]?.trim().toLowerCase() ?? '';
  const extension = IMAGE_TYPES[type];
  if (!extension) return fail(env, 'unsupported_image_type', 415, { accepted: Object.keys(IMAGE_TYPES) });

  const bytes = await request.arrayBuffer();
  if (bytes.byteLength === 0) return fail(env, 'empty_body', 400);
  if (bytes.byteLength > LIMITS.image_bytes) {
    return fail(env, 'image_too_large', 413, { limit_bytes: LIMITS.image_bytes, bytes: bytes.byteLength });
  }

  const key = `menus/${caller.vendorId}/${crypto.randomUUID()}.${extension}`;
  await env.MENU_PHOTOS.put(key, bytes, { httpMetadata: { contentType: type } });

  const extraction = await extractDraft(env, bytes, type);
  if (!extraction.ok) {
    // the draft failed: keep nothing the vendor cannot see or use again
    await env.MENU_PHOTOS.delete(key);
    // The reason, in the menu worker's own words, goes out with the code. The
    // browser picks its sentence from `error` (in the vendor's language) and
    // this field is the only place the underlying cause survives.
    return fail(env, extraction.code, extraction.status, extraction.message ? { message: extraction.message } : {});
  }
  return json(env, { photo_key: key, published: false, draft: extraction.draft });
}

export async function read(env: Env, request: Request, key: string): Promise<Response> {
  const match = KEY_PATTERN.exec(key);
  if (!match) return fail(env, 'not_found', 404);
  const caller = await identify(env, request);
  const token = bearer(request);
  const owner = caller.ok && caller.vendorId === match[1];
  if (!owner && !(token !== '' && (await isAdmin(env, token)))) {
    return fail(env, caller.ok || caller.code !== 'unauthorized' ? 'forbidden' : 'unauthorized', caller.ok ? 403 : 401);
  }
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
