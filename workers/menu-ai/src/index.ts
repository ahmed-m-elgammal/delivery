// The whole worker: two routes, one shared secret, no state.
//
// POST /translate  menu text in, the other language out
// POST /extract    menu photo in, a draft menu out (nothing published)
// GET  /health     the provider, the model ids and the limits in force
//
// Every request, including an unknown path, needs the internal shared secret
// header. There is no public route: the Flutter app never talks to this worker
// and never holds the secret. The app calls our backend, the backend calls here.

import { EXTRACT_MODEL, LIMITS, PROVIDER, TRANSLATE_MODEL } from './config.ts';
import { extract } from './extract.ts';
import { fail, json, sameSecret, type Env } from './http.ts';
import { translate } from './translate.ts';

const SECRET_HEADER = 'x-internal-secret';

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const expected = env.INTERNAL_SHARED_SECRET ?? '';
    if (expected === '') return fail('not_configured', 500);
    const given = request.headers.get(SECRET_HEADER) ?? '';
    if (given === '' || !sameSecret(given, expected)) return fail('unauthorized', 401);

    const path = new URL(request.url).pathname.replace(/\/+$/, '') || '/';
    if (request.method === 'GET' && path === '/health') {
      return json({
        ok: true,
        provider: PROVIDER,
        models: { translate: TRANSLATE_MODEL, extract: EXTRACT_MODEL },
        limits: { image_bytes: LIMITS.image_bytes, translate_chars: LIMITS.translate_chars },
        object_input: 'not_enabled',
      });
    }
    if (request.method !== 'POST') return fail('method_not_allowed', 405, { allowed: ['POST'] });

    if (path === '/translate') return translate(request, env);
    if (path === '/extract') return extract(request, env);
    return fail('not_found', 404, { routes: ['/translate', '/extract', '/health'] });
  },
};
