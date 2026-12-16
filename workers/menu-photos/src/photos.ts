// Upload a menu photo (stored in R2, then read by the menu worker) and read a
// stored photo back for the vendor who owns it or an admin.

import { identify, isAdmin, bearer } from './auth.ts';
import { neuronsFor, refine, reserve } from './budget.ts';
import { IMAGE_TYPES, KEY_PATTERN, LIMITS, THUMB_PATTERN, WORST_PHOTO_NEURONS, isPublicKey } from './config.ts';
import { extractDraft } from './extract.ts';
import { allowedOrigin, fail, json, photoCache, type Ctx, type Env } from './http.ts';

/** The type an extension was uploaded as, for an object with no httpMetadata. */
function typeOfExtension(extension: string): string {
  for (const [type, ext] of Object.entries(IMAGE_TYPES)) {
    if (ext === extension) return type;
  }
  return 'application/octet-stream';
}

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

  // The allowance is reserved before the model is called, never after: a gate
  // that refuses once the neurons are already spent is not a gate. Anything but
  // a clear yes is not a yes, so an unreadable ledger fails closed.
  // The ledger is keyed on auth.uid() (0117_menu_ai_usage.sql): the account is
  // the signed-in user, not the restaurant. Sending the restaurant id here is
  // refused by the function's guard with 42501, which answers 502 to every
  // upload and reads like a broken ledger. caller.userId is that user.
  const reservation = await reserve(env, caller.token, caller.userId, WORST_PHOTO_NEURONS);
  if (reservation.kind === 'unavailable') return fail(env, 'budget_unavailable', 502);
  if (reservation.kind === 'refused') {
    return fail(env, 'quota', 429, {
      used_neurons: Math.round(reservation.used * 1000) / 1000,
      ceiling_neurons: reservation.ceiling,
    });
  }

  const key = `menus/${caller.vendorId}/${crypto.randomUUID()}.${extension}`;
  await env.MENU_PHOTOS.put(key, bytes, { httpMetadata: { contentType: type } });

  const extraction = await extractDraft(env, bytes, type);
  if (!extraction.ok) {
    // the draft failed: keep nothing the vendor cannot see or use again. The
    // reservation is left standing, because a failed pass may still have spent
    // neurons and over-counting costs a vendor one page.
    await env.MENU_PHOTOS.delete(key);
    return fail(env, extraction.code, extraction.status);
  }
  // Replace the worst case with what the call actually cost. A draft that
  // reported no token counts leaves the reservation standing: a missing count is
  // not a free call.
  const cost = neuronsFor(extraction.usage);
  if (cost !== null) await refine(env, caller.token, caller.userId, reservation.day, reservation.neurons, cost);
  return json(env, { photo_key: key, published: false, usage_neurons: cost, draft: extraction.draft });
}

/**
 * A menu photo or a vendor's logo or cover, for anybody: the customer app's item
 * page, home card and vendor page. These are public content - the vendor took
 * the photo to sell the dish with, and the logo to be known by - so this route
 * carries no token, no vendor check and no allowance. It serves only a key an
 * upload route could have written (isPublicKey), so it cannot read anything else
 * out of the bucket, and there is no listing.
 *
 * The address is immutable: the key carries a fresh uuid per upload, so the
 * bytes at a key never change and a replaced photo is a new address. So it is
 * cached for a year rather than a day, and it revalidates for free with the
 * object's own ETag: a phone that already holds the picture sends the tag back
 * and R2 answers with no body, which costs one round trip instead of 250 KB.
 *
 * The edge holds a copy too, keyed on the object key rather than the request, so
 * a second customer of the same dish never wakes the R2 path at all. That copy
 * lives a minute (`s-maxage=60`), not the year the browser is given, because a
 * delete can only purge the colo that handled it: measured on the live worker, a
 * deleted photo kept being served from the colo that had cached it, with an `age`
 * of 117 s. A minute bounds that. A replaced picture is a new key, so the minute
 * never applies to the picture a vendor is looking at.
 *
 * The fallback below is never put in the edge cache: it exists to be replaced the
 * moment a thumbnail is written, and a year of a stale fallback is exactly the
 * bug that would cause.
 */
export async function readPublic(env: Env, request: Request, key: string, ctx?: Ctx): Promise<Response> {
  if (!isPublicKey(key)) return fail(env, 'not_found', 404);
  const cache = photoCache(env);
  const cacheKey = cacheKeyOf(key);
  // a cache that is missing, disabled or unhappy must never fail the request:
  // the bucket is the source of truth and the edge is an optimisation
  const cached = cache ? await cache.match(cacheKey).catch(() => undefined) : undefined;
  if (cached) {
    // the browser's own revalidation still has to be answered, and answering it
    // from the cached copy is the whole point: no worker-to-R2 round trip
    const tag = cached.headers.get('etag');
    if (tag && request.headers.get('if-none-match') === tag) {
      return new Response(null, { status: 304, headers: cached.headers });
    }
    return cached;
  }
  const object = await env.MENU_PHOTOS.get(key, { onlyIf: request.headers });
  if (!object) {
    // A thumbnail that is not there yet is a photo uploaded before thumbnails
    // existed, or one whose thumbnail failed to store. Serving the full picture
    // costs the bytes the thumbnail was meant to save, but it never leaves a
    // customer looking at a broken tile or an empty slot: the picture is right,
    // it is only bigger than it needed to be. Short-lived, so it heals itself
    // once the thumbnail is written.
    const match = THUMB_PATTERN.exec(key);
    if (match) {
      // The original keeps the extension of the type it was uploaded as
      // (IMAGE_TYPES: jpg, png or webp) and a thumbnail key does not carry that
      // extension, so asking only for .jpg answered 404 for a png or webp
      // original - the opposite of what this fallback is for. First one that
      // exists wins; only one of them can.
      for (const extension of Object.values(IMAGE_TYPES)) {
        const original = await env.MENU_PHOTOS.get(`menus/${match[1]}/${match[2]}.${extension}`);
        if (!original?.body) continue;
        return new Response(original.body, {
          headers: {
            'content-type': original.httpMetadata?.contentType ?? typeOfExtension(extension),
            'cache-control': 'public, max-age=300',
            'x-content-type-options': 'nosniff',
            'access-control-allow-origin': '*',
            'x-photo-thumb': 'missing',
          },
        });
      }
    }
    return fail(env, 'not_found', 404);
  }
  const headers = {
    etag: object.httpEtag ?? '',
    'cache-control': 'public, max-age=31536000, immutable',
    // the browser must not second-guess the type of what it is served
    'x-content-type-options': 'nosniff',
    'access-control-allow-origin': '*',
  };
  // a matching If-None-Match comes back as an object with no body: nothing to send
  if (!object.body) return new Response(null, { status: 304, headers });
  const response = new Response(object.body, {
    headers: { ...headers, 'content-type': object.httpMetadata?.contentType ?? 'application/octet-stream' },
  });
  if (cache) {
    // Two lifetimes in one header, because the browser and the edge read
    // different directives: `max-age` is the browser's year, `s-maxage` is the
    // shared cache's minute. A minute is the bound on staleness a delete cannot
    // reach: it purges the colo that handled it, and every other colo drops its
    // copy when that minute is up. Written this way the cached copy still tells
    // the browser a year, which the previous split (an hour in the cached
    // headers) did not.
    const forEdge = new Response(response.clone().body, {
      headers: {
        ...Object.fromEntries(response.headers),
        'cache-control': 'public, max-age=31536000, immutable, s-maxage=60',
      },
    });
    const put = cache.put(cacheKey, forEdge).catch(() => undefined);
    if (ctx) ctx.waitUntil(put);
    else await put;
  }
  return response;
}

/**
 * The edge cache's key for an object: the object key, never the request, so a
 * query string or an extra header cannot fill the cache with the same picture
 * under a dozen names.
 */
export function cacheKeyOf(key: string): Request {
  return new Request(`https://menu-photos.edge/${key}`);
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
