// POST /photos        a signed-in vendor uploads one menu photo, gets a draft
// POST /photos/item   a signed-in vendor uploads one item's own picture, and
//                     gets its key with no draft and no neurons: the reader is
//                     for reading a printed menu, not for picturing a dish. A
//                     multipart body also carries the 256 px thumbnail, stored
//                     beside the photo at <uuid>.thumb.jpg
// POST /photos/thumb?key=<photo key>  the owner stores the thumbnail for a photo
//                     already in the bucket: the backfill, and a repair
// DELETE /photos/<photo key>  the owner removes a photo and its thumbnail, but
//                     not while an item still points at it
// GET  /photos/<key>  the owning vendor or an admin reads the photo back
// GET  /menu/<vendor>/<file>  anyone reads a menu photo: the customer app's item
//                     page, so it carries no token and no allowance
// POST /branding?kind=logo|cover  a signed-in vendor uploads its logo or cover,
//                     gets the key to save on its own row (0189); no model call
// GET  /brand/<vendor>/<file>  anyone reads a logo or cover, same as /menu/
// GET  /library/<product>/<file>  anyone reads a library product's picture: the
//                     vendor dashboard's library screen, which every vendor
//                     reads, so the same picture is served to all of them
// GET  /branding/<key>  the owning vendor reads its own picture back, which is
//                     how the dashboard checks one really landed before it
//                     writes the key to its row
// DELETE /branding/<key>  the owning vendor removes a picture its row has
//                     stopped pointing at
// POST /translate     a signed-in vendor translates one menu line
// Nothing here publishes: the draft goes through the import queue and an admin.
// Both model routes reserve the vendor's daily allowance before the call, so
// neither is a way around the other.

import {
  BRANDING_KINDS,
  brandingKind,
  deleteBranding,
  readBranding,
  uploadBranding,
} from './branding.ts';
import { libraryKeyOnMenuPath } from './config.ts';
import { corsHeaders, fail, type Ctx, type Env } from './http.ts';
import { deleteItemPhoto, uploadItemPhoto, uploadThumb } from './item-photos.ts';
import { read, readPublic, upload } from './photos.ts';
import { translate } from './translate.ts';

/**
 * The decoded rest of a path, or null when the escape is malformed.
 *
 * `decodeURIComponent('/menu/%zz')` throws, and a throw inside the handler is a
 * 500 for a request that simply named nothing: a bad escape is a 404, the same
 * answer this route gives to any other address it does not know.
 */
function decoded(rest: string): string | null {
  try {
    return decodeURIComponent(rest);
  } catch {
    return null;
  }
}

export default {
  async fetch(request: Request, env: Env, ctx?: Ctx): Promise<Response> {
    // A HEAD asks the same question a GET does and wants only the answer's
    // shape: whether the picture is there and what it is. Every read route here
    // is a GET, so a HEAD used to fall through to the 404 and a client probing a
    // good picture read it as missing. Answer it as a GET and drop the body.
    if (request.method === 'HEAD') {
      const response = await handle(new Request(request.url, { method: 'GET', headers: request.headers }), env, ctx);
      return new Response(null, { status: response.status, headers: response.headers });
    }
    return handle(request, env, ctx);
  },
};

async function handle(request: Request, env: Env, ctx?: Ctx): Promise<Response> {
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: corsHeaders(env) });
    const path = new URL(request.url).pathname.replace(/\/+$/, '');
    // one item's own picture, set by hand: stored like a menu photo, with no
    // draft, no model call and no neurons
    if (request.method === 'POST' && path === '/photos/item') return uploadItemPhoto(env, request);
    // the thumbnail for a photo already in the bucket: the backfill, and a repair
    if (request.method === 'POST' && path === '/photos/thumb') {
      const key = (new URL(request.url).searchParams.get('key') ?? '').trim();
      if (key === '') return fail(env, 'missing_key', 400);
      return uploadThumb(env, request, key);
    }
    // the owner removing a photo it no longer uses, with the thumbnail beside it
    if (request.method === 'DELETE' && path.startsWith('/photos/')) {
      const rest = decoded(path.slice('/photos/'.length));
      if (rest === null) return fail(env, 'not_found', 404);
      return deleteItemPhoto(env, request, rest);
    }
    if (request.method === 'POST' && path === '/photos') return upload(env, request);
    // the vendor's own logo or cover: stored like a menu photo, but with no
    // draft, no approval queue and no neurons spent
    if (request.method === 'POST' && path === '/branding') {
      const kind = brandingKind(new URL(request.url).searchParams.get('kind'));
      if (!kind) return fail(env, 'invalid_kind', 400, { accepted: BRANDING_KINDS });
      return uploadBranding(env, request, kind);
    }
    // Held back until Ali has read the Arabic refusal this route answers with: a
    // route whose only refusal sentence is English must not ship. Setting
    // TRANSLATE_ROUTE=on in wrangler.toml is the whole of turning it on, and
    // dropping this guard is the whole of removing the hold.
    if (request.method === 'POST' && path === '/translate') {
      if (env.TRANSLATE_ROUTE !== 'on') return fail(env, 'translate_not_enabled', 501);
      return translate(env, request);
    }
    // the customer app's read of a menu photo: /menu/<vendor>/<file> is the
    // stored object menus/<vendor>/<file>, and only a key the gateway itself
    // would have written is served (photos.ts)
    if (request.method === 'GET' && path.startsWith('/menu/')) {
      const rest = decoded(path.slice('/menu/'.length));
      if (rest === null) return fail(env, 'not_found', 404);
      // an item added from the library carries a library key, and both apps ask
      // for it on this route because that is how an item's picture is addressed
      // (config.ts, libraryKeyOnMenuPath). Answer it here instead of 404ing the
      // tile: the library's own route serves the same object.
      const library = libraryKeyOnMenuPath(rest);
      if (library) return readPublic(env, request, library, ctx);
      return readPublic(env, request, `menus/${rest}`, ctx);
    }
    // a library product's picture: /library/<product>/<file> is the stored
    // object library/<product>/<file>. It carries no token because every vendor
    // reads the same picture of the same product, and a card on a phone draws it
    // before anyone has signed in.
    if (request.method === 'GET' && path.startsWith('/library/')) {
      const rest = decoded(path.slice('/library/'.length));
      if (rest === null) return fail(env, 'not_found', 404);
      return readPublic(env, request, `library/${rest}`, ctx);
    }
    // the customer app's read of a logo or cover: /brand/<vendor>/<file> is the
    // stored object brands/<vendor>/<file>
    if (request.method === 'GET' && path.startsWith('/brand/')) {
      const rest = decoded(path.slice('/brand/'.length));
      if (rest === null) return fail(env, 'not_found', 404);
      return readPublic(env, request, `brands/${rest}`, ctx);
    }
    // the owner's own picture, for the confirm and cleanup steps of the
    // dashboard: /branding/<key> is the stored object brands/<vendor>/<file>
    if (request.method === 'GET' && path.startsWith('/branding/')) {
      const rest = decoded(path.slice('/branding/'.length));
      if (rest === null) return fail(env, 'not_found', 404);
      return readBranding(env, request, `brands/${rest}`);
    }
    if (request.method === 'DELETE' && path.startsWith('/branding/')) {
      const rest = decoded(path.slice('/branding/'.length));
      if (rest === null) return fail(env, 'not_found', 404);
      return deleteBranding(env, request, `brands/${rest}`);
    }
    if (request.method === 'GET' && path.startsWith('/photos/')) {
      const rest = decoded(path.slice('/photos/'.length));
      if (rest === null) return fail(env, 'not_found', 404);
      return read(env, request, rest);
    }
    return fail(env, 'not_found', 404);
}
