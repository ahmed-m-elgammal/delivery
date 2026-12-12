// POST /photos        a signed-in vendor uploads one menu photo, gets a draft
// GET  /photos/<key>  the owning vendor or an admin reads the photo back
// GET  /menu/<vendor>/<file>  anyone reads a menu photo: the customer app's item
//                     page, so it carries no token and no allowance
// POST /translate     a signed-in vendor translates one menu line
// Nothing here publishes: the draft goes through the import queue and an admin.
// Both model routes reserve the vendor's daily allowance before the call, so
// neither is a way around the other.

import { corsHeaders, fail, type Env } from './http.ts';
import { read, readPublic, upload } from './photos.ts';
import { translate } from './translate.ts';

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: corsHeaders(env) });
    const path = new URL(request.url).pathname.replace(/\/+$/, '');
    if (request.method === 'POST' && path === '/photos') return upload(env, request);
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
      return readPublic(env, `menus/${decodeURIComponent(path.slice('/menu/'.length))}`);
    }
    if (request.method === 'GET' && path.startsWith('/photos/')) {
      return read(env, request, decodeURIComponent(path.slice('/photos/'.length)));
    }
    return fail(env, 'not_found', 404);
  },
};
