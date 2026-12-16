// A vendor's own picture of one item, stored where a menu photo lives and read
// by the same public route, without the reader.
//
// The AI reader (POST /photos) exists to turn a photographed printed menu into
// item names and prices (workers/menu-ai). It is not how an item gets its
// picture: a sandwich, a burger or a bottle of water is photographed on its own
// and set on the item by hand. So this route reserves no neurons, asks the menu
// worker nothing and keeps no draft. It stores the picture under
// menus/<vendor>/<uuid>.<ext> and answers its key.
//
// The key this route answers is what the dashboard writes straight onto the
// item with set_item_photo (0194), the shape set_vendor_branding uses for a
// logo: the picture is live at once and no admin approves it, because a picture
// is not a price. The older path, a photo_ref queued in item_edits.proposed
// (0169), still applies for anything a build from before that queued. The
// customer app already reads items.image_key and draws the picture from
// /menu/<vendor>/<file>, so nothing in the app changes.
//
// An upload reserves the account's day before a byte is stored (0193), the way
// /photos reserves the day's neurons: a refusal happens before anything is
// written.

import { identify } from './auth.ts';
import { reserveUpload } from './allowance.ts';
import { IMAGE_TYPES, LIMITS } from './config.ts';
import { fail, json, type Env } from './http.ts';

export async function uploadItemPhoto(env: Env, request: Request): Promise<Response> {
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
  const key = `menus/${caller.vendorId}/${crypto.randomUUID()}.${extension}`;
  await env.MENU_PHOTOS.put(key, bytes, { httpMetadata: { contentType: type } });
  return json(env, {
    kind: 'item',
    key,
    used_uploads: reservation.used,
    ceiling_uploads: reservation.ceiling,
  });
}
