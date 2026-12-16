// A vendor's own picture of one item, stored where a menu photo lives and read
// by the same public route, without the reader.
//
// The AI reader (POST /photos) exists to turn a photographed printed menu into
// item names and prices (workers/menu-ai). It is not how an item gets its
// picture: a sandwich, a burger or a bottle of water is photographed on its own
// and set on the item by hand. So this route reserves no neurons, asks the menu
// worker nothing and keeps no draft.
//
// Two sizes, one upload. Every slot that shows an item photo in either app is 84
// logical pixels or less - 252 device pixels at 3x - so a 1200 px original sent
// to fill one is about thirteen times the bytes the screen uses. The dashboard
// therefore sends the full picture and a 256 px thumbnail in one request, and
// this route stores both: `menus/<vendor>/<uuid>.<ext>` and, beside it,
// `menus/<vendor>/<uuid>.thumb.jpg`. The thumbnail's key is derived from the
// photo's own key (thumbKeyOf in config.ts), so nothing in the database has to
// learn about it: the item still points at one key, and a slot that wants the
// small picture asks for the same address with `.thumb` before the extension.
//
// A request that carries only one picture is still accepted and still stored: a
// build from before the thumbnail existed, and the backfill that fills in
// thumbnails for photos already in the bucket, both look like that.
//
// The key this route answers is what the dashboard writes straight onto the item
// with set_item_photo (0195), the shape set_vendor_branding uses for a logo: the
// picture is live at once and no admin approves it, because a picture is not a
// price.
//
// An upload reserves the account's day before a byte is stored (0194), the way
// /photos reserves the day's neurons: a refusal happens before anything is
// written. One request is one upload however many sizes it carries.

import { identify, supabaseUrl } from './auth.ts';
import { reserveUpload } from './allowance.ts';
import { IMAGE_TYPES, LIMITS, thumbKeyOf } from './config.ts';
import { fail, json, photoCache, type Env } from './http.ts';
import { cacheKeyOf } from './photos.ts';

interface Picture {
  bytes: ArrayBuffer;
  type: string;
  extension: string;
}

type Rejected = { problem: 'bad_type' | 'empty' | 'too_large'; bytes?: number };

/** One picture from a body, checked against the same rules a plain upload meets. */
async function pictureOf(value: unknown): Promise<Picture | Rejected | null> {
  if (!(value instanceof Blob)) return null;
  const type = (value.type ?? '').split(';')[0]?.trim().toLowerCase() ?? '';
  const extension = IMAGE_TYPES[type];
  if (!extension) return { problem: 'bad_type' };
  const bytes = await value.arrayBuffer();
  if (bytes.byteLength === 0) return { problem: 'empty' };
  if (bytes.byteLength > LIMITS.image_bytes) return { problem: 'too_large', bytes: bytes.byteLength };
  return { bytes, type, extension };
}

const isRejected = (value: unknown): value is Rejected =>
  typeof value === 'object' && value !== null && 'problem' in value;

export async function uploadItemPhoto(env: Env, request: Request): Promise<Response> {
  const caller = await identify(env, request);
  if (!caller.ok) {
    return fail(env, caller.code, caller.status, caller.upstream ? { upstream_status: caller.upstream } : {});
  }

  const contentType = (request.headers.get('content-type') ?? '').split(';')[0]?.trim().toLowerCase() ?? '';
  let full: Picture | null = null;
  let thumb: Picture | null = null;

  if (contentType === 'multipart/form-data') {
    const form = await request.formData().catch(() => null);
    if (!form) return fail(env, 'empty_body', 400);
    const photo = await pictureOf(form.get('photo'));
    if (photo === null) return fail(env, 'empty_body', 400);
    if (isRejected(photo)) {
      if (photo.problem === 'bad_type') return fail(env, 'unsupported_image_type', 415, { accepted: Object.keys(IMAGE_TYPES) });
      if (photo.problem === 'empty') return fail(env, 'empty_body', 400);
      return fail(env, 'image_too_large', 413, { limit_bytes: LIMITS.image_bytes, bytes: photo.bytes });
    }
    full = photo;
    const small = form.get('thumb');
    if (small !== null && small !== '') {
      const checked = await pictureOf(small);
      if (isRejected(checked)) {
        if (checked.problem === 'bad_type') return fail(env, 'unsupported_image_type', 415, { field: 'thumb', accepted: ['image/jpeg'] });
        if (checked.problem === 'empty') return fail(env, 'empty_body', 400, { field: 'thumb' });
        return fail(env, 'image_too_large', 413, { field: 'thumb', limit_bytes: LIMITS.image_bytes });
      }
      if (checked !== null) {
        // the thumbnail is always JPEG: it comes from the dashboard's canvas, and
        // the key it is stored under says so
        if (checked.type !== 'image/jpeg') return fail(env, 'unsupported_image_type', 415, { field: 'thumb', accepted: ['image/jpeg'] });
        if (checked.bytes.byteLength > LIMITS.thumb_bytes) {
          return fail(env, 'thumb_too_large', 413, { field: 'thumb', limit_bytes: LIMITS.thumb_bytes });
        }
        thumb = checked;
      }
    }
  } else {
    const single = await pictureOf(new Blob([await request.arrayBuffer()], { type: contentType }));
    if (single === null) return fail(env, 'empty_body', 400);
    if (isRejected(single)) {
      if (single.problem === 'bad_type') return fail(env, 'unsupported_image_type', 415, { accepted: Object.keys(IMAGE_TYPES) });
      if (single.problem === 'empty') return fail(env, 'empty_body', 400);
      return fail(env, 'image_too_large', 413, { limit_bytes: LIMITS.image_bytes, bytes: single.bytes });
    }
    full = single;
  }

  // the picture is good enough to store, so the day is asked for before it is
  // stored: a refused upload leaves nothing behind
  const reservation = await reserveUpload(env, caller.token, 'item_photo_reserve_upload');
  if (reservation.kind === 'unavailable') return fail(env, 'allowance_unavailable', 502);
  if (reservation.kind === 'refused') {
    return fail(env, 'item_photo_quota', 429, {
      used_uploads: reservation.used,
      ceiling_uploads: reservation.ceiling,
    });
  }

  // the same prefix a menu photo has, so menu_photo_key_of_vendor (0168) accepts
  // it and the app's own /menu/ address works unchanged. A fresh uuid per
  // upload, so a replaced picture is a new address and no cache serves the old.
  const id = crypto.randomUUID();
  const key = `menus/${caller.vendorId}/${id}.${full.extension}`;
  await env.MENU_PHOTOS.put(key, full.bytes, { httpMetadata: { contentType: full.type } });
  let thumbKey: string | null = null;
  if (thumb !== null) {
    thumbKey = thumbKeyOf(key);
    if (thumbKey !== null) await env.MENU_PHOTOS.put(thumbKey, thumb.bytes, { httpMetadata: { contentType: 'image/jpeg' } });
  }
  return json(env, {
    kind: 'item',
    key,
    thumb_key: thumbKey,
    used_uploads: reservation.used,
    ceiling_uploads: reservation.ceiling,
  });
}

/**
 * Store a thumbnail beside a photo that is already in the bucket.
 *
 * This exists for two things: the backfill of photos uploaded before thumbnails
 * existed, and repairing one that is missing. It is the owner's own call, checked
 * against their staff rows like every other write, and it reserves nothing: no
 * picture is being added, and no model is called. The key is the photo's, not the
 * thumbnail's, so a caller cannot name a key it does not own.
 */
export async function uploadThumb(env: Env, request: Request, key: string): Promise<Response> {
  const caller = await identify(env, request);
  if (!caller.ok) {
    return fail(env, caller.code, caller.status, caller.upstream ? { upstream_status: caller.upstream } : {});
  }
  const thumbKey = thumbKeyOf(key);
  if (thumbKey === null || !thumbKey.startsWith(`menus/${caller.vendorId}/`)) {
    // the same answer a stranger gets: a key that is not this vendor's photo
    return fail(env, 'not_your_vendor', 403);
  }
  const type = (request.headers.get('content-type') ?? '').split(';')[0]?.trim().toLowerCase() ?? '';
  if (type !== 'image/jpeg') return fail(env, 'unsupported_image_type', 415, { accepted: ['image/jpeg'] });
  const bytes = await request.arrayBuffer();
  if (bytes.byteLength === 0) return fail(env, 'empty_body', 400);
  if (bytes.byteLength > LIMITS.thumb_bytes) {
    return fail(env, 'thumb_too_large', 413, { limit_bytes: LIMITS.thumb_bytes, bytes: bytes.byteLength });
  }
  // the photo has to be there: a thumbnail for nothing is garbage in the bucket
  const original = await env.MENU_PHOTOS.get(key);
  if (!original) return fail(env, 'not_found', 404, { key });
  await env.MENU_PHOTOS.put(thumbKey, bytes, { httpMetadata: { contentType: 'image/jpeg' } });
  return json(env, { thumb_key: thumbKey, bytes: bytes.byteLength });
}

/**
 * Remove a photo the vendor no longer uses, and the thumbnail beside it.
 *
 * Without this a replaced picture sits in the bucket for ever: every upload is a
 * new uuid, so nothing overwrites the old object. With a thumbnail beside each
 * photo that would be two orphaned objects per replacement, so the two are
 * deleted together here.
 *
 * It refuses while an item still points at the key (`photo_in_use`), because a
 * delete is the one write that can leave a live menu drawing a broken picture.
 * The check reads the vendor's own items on their own token, so row level
 * security decides what counts as in use, exactly as it does everywhere else.
 */
export async function deleteItemPhoto(env: Env, request: Request, key: string): Promise<Response> {
  const caller = await identify(env, request);
  if (!caller.ok) {
    return fail(env, caller.code, caller.status, caller.upstream ? { upstream_status: caller.upstream } : {});
  }
  const thumbKey = thumbKeyOf(key);
  if (thumbKey === null || !thumbKey.startsWith(`menus/${caller.vendorId}/`)) {
    return fail(env, 'not_your_vendor', 403);
  }
  const inUse = await keyInUse(env, caller.token, key);
  if (inUse === 'unknown') return fail(env, 'items_unavailable', 502);
  if (inUse) return fail(env, 'photo_in_use', 409, { key });
  await env.MENU_PHOTOS.delete(key);
  await env.MENU_PHOTOS.delete(thumbKey);
  // and the edge copies, or a colo that already has the picture would keep
  // serving something the vendor deleted. Only the colo that runs this call can
  // be cleared from here; the rest drop theirs when the hour is up.
  const cache = photoCache(env);
  let purged = false;
  if (cache) {
    const photo = await cache.delete(cacheKeyOf(key)).catch(() => false);
    const thumb = await cache.delete(cacheKeyOf(thumbKey)).catch(() => false);
    purged = photo || thumb;
  }
  return json(env, { deleted: true, key, thumb_key: thumbKey, edge_purged: purged });
}

/** Whether a live item still points at this key. Unknown is not "no". */
async function keyInUse(env: Env, token: string, key: string): Promise<boolean | 'unknown'> {
  const url = `${supabaseUrl(env)}/rest/v1/items?select=id&image_key=eq.${encodeURIComponent(key)}&limit=1`;
  const response = await fetch(url, {
    headers: { apikey: env.SUPABASE_ANON_KEY.trim(), authorization: `Bearer ${token}` },
  }).catch(() => null);
  if (!response?.ok) return 'unknown';
  const rows = (await response.json().catch(() => null)) as unknown;
  return Array.isArray(rows) && rows.length > 0;
}
