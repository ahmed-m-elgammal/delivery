// The whole worker: two routes, one shared secret, no state.
//
// POST /translate  menu text in, the other language out
// POST /extract    menu photo in, a draft menu out (nothing published)
// GET  /health     the provider, the model ids and the limits in force
//
// How a caller reaches this worker depends on where it runs:
//
//   production  no workers.dev address at all (wrangler.toml: workers_dev =
//               false). The only way in is the menu photos gateway's MENU_AI
//               service binding, which never leaves Cloudflare.
//   preview     public, because a pull request deploy has to be callable by the
//               proof, and it holds a secret of its own.
//
// The shared secret header is defence in depth, not the way in: when
// INTERNAL_SHARED_SECRET is set it is enforced on every request; when it is not
// set the worker is answering only through a binding, and there is no secret for
// Ali to paste. GET /health says which of the two it is.

import { EXTRACT_MODEL, LIMITS, PROVIDER, TRANSLATE_MODEL } from './config.ts';
import { extract } from './extract.ts';
import { fail, json, sameSecret, type Env } from './http.ts';
import { translate } from './translate.ts';

const SECRET_HEADER = 'x-internal-secret';

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const expected = env.INTERNAL_SHARED_SECRET ?? '';
    const gate = expected === '' ? 'off' : 'on';
    const given = request.headers.get(SECRET_HEADER) ?? '';
    if (gate === 'on' && (given === '' || !sameSecret(given, expected))) return fail('unauthorized', 401);

    const path = new URL(request.url).pathname.replace(/\/+$/, '') || '/';
    if (request.method === 'GET' && path === '/health') {
      return json({
        ok: true,
        provider: PROVIDER,
        models: { translate: TRANSLATE_MODEL, extract: EXTRACT_MODEL },
        limits: { image_bytes: LIMITS.image_bytes, translate_chars: LIMITS.translate_chars },
        object_input: 'not_enabled',
        secret_gate: gate,
      });
    }
    if (request.method !== 'POST') return fail('method_not_allowed', 405, { allowed: ['POST'] });

    if (path === '/translate') return translate(request, env);
    if (path === '/extract') return extract(request, env);
    return fail('not_found', 404, { routes: ['/translate', '/extract', '/health'] });
  },
};
