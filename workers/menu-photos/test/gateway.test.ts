// The gateway against fakes: Supabase over a stubbed fetch, R2 and the menu
// worker as in-memory objects. Run with `npm test`.
import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import worker from '../src/index.ts';
import type { Env } from '../src/http.ts';

const VENDOR = '11111111-1111-4111-8111-111111111111';
const OTHER = '22222222-2222-4222-8222-222222222222';
const USER = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const SECRET = 'shared-secret-for-tests';

let stored: Map<string, { bytes: ArrayBuffer; type: string }>;
let aiCalls: Array<{ secret: string | null; type: string | null; size: number }>;
let aiReply: () => Response;
let staff: string[];
let admin: boolean;
let realFetch: typeof fetch;

function env(withSecret = true): Env {
  return {
    SUPABASE_URL: 'https://db.test',
    SUPABASE_ANON_KEY: 'anon',
    ALLOWED_ORIGIN: 'https://dash.test',
    INTERNAL_SHARED_SECRET: withSecret ? SECRET : undefined,
    MENU_PHOTOS: {
      async put(key, value, options) {
        stored.set(key, { bytes: value, type: options.httpMetadata.contentType });
      },
      async get(key) {
        const hit = stored.get(key);
        if (!hit) return null;
        return { body: new Blob([hit.bytes]).stream(), httpMetadata: { contentType: hit.type } };
      },
      async delete(key) {
        stored.delete(key);
      },
    },
    MENU_AI: {
      async fetch(request) {
        aiCalls.push({
          secret: request.headers.get('x-internal-secret'),
          type: request.headers.get('content-type'),
          size: (await request.arrayBuffer()).byteLength,
        });
        return aiReply();
      },
    },
  };
}

beforeEach(() => {
  stored = new Map();
  aiCalls = [];
  staff = [VENDOR];
  admin = false;
  aiReply = () => Response.json({ status: 'draft', published: false, items: [{ name: { ar: 'شاورما' } }] });
  realFetch = globalThis.fetch;
  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = String(input);
    const auth = new Headers(init?.headers).get('authorization');
    if (url.endsWith('/auth/v1/user')) {
      return auth === 'Bearer good' ? Response.json({ id: USER }) : new Response('{}', { status: 401 });
    }
    if (url.includes('/rest/v1/vendor_staff')) return Response.json(staff.map((vendor_id) => ({ vendor_id })));
    if (url.endsWith('/rest/v1/rpc/is_admin')) return Response.json(admin);
    throw new Error(`unexpected fetch ${url}`);
  }) as typeof fetch;
});

afterEach(() => {
  globalThis.fetch = realFetch;
});

const post = (token: string | null, body: BodyInit | null, type = 'image/jpeg', withSecret = true) =>
  worker.fetch(
    new Request('https://w.test/photos', {
      method: 'POST',
      headers: { 'content-type': type, ...(token ? { authorization: `Bearer ${token}` } : {}) },
      body,
    }),
    env(withSecret),
  );

test('with no secret set the upload still works and the menu worker gets no secret header', async () => {
  const response = await post('good', new Uint8Array([1, 2, 3]), 'image/jpeg', false);
  assert.equal(response.status, 200);
  assert.deepEqual(aiCalls, [{ secret: null, type: 'image/jpeg', size: 3 }]);
});

test('a vendor upload is stored under their restaurant and returns the draft, unpublished', async () => {
  const response = await post('good', new Uint8Array([1, 2, 3]));
  assert.equal(response.status, 200);
  const body = (await response.json()) as { photo_key: string; published: boolean; draft: { items: unknown[] } };
  assert.match(body.photo_key, new RegExp(`^menus/${VENDOR}/[0-9a-f-]{36}\\.jpg$`));
  assert.equal(body.published, false);
  assert.equal(body.draft.items.length, 1);
  assert.equal(stored.size, 1);
  assert.deepEqual(aiCalls, [{ secret: SECRET, type: 'image/jpeg', size: 3 }]);
  assert.equal(response.headers.get('access-control-allow-origin'), 'https://dash.test');
});

test('with no ALLOWED_ORIGIN the gateway answers any origin, and the token is still required', async () => {
  const open = { ...env(), ALLOWED_ORIGIN: '' };
  const preflight = await worker.fetch(new Request('https://w.test/photos', { method: 'OPTIONS' }), open);
  assert.equal(preflight.headers.get('access-control-allow-origin'), '*');
  const noToken = await worker.fetch(new Request('https://w.test/photos', { method: 'POST', headers: { 'content-type': 'image/jpeg' }, body: new Uint8Array([1]) }), open);
  assert.equal(noToken.status, 401);
});

test('no token or a bad token is refused before anything is stored or sent to the model', async () => {
  for (const token of [null, 'bad']) {
    const response = await post(token, new Uint8Array([1]));
    assert.equal(response.status, 401);
  }
  assert.equal(stored.size, 0);
  assert.equal(aiCalls.length, 0);
});

test('signed in but not restaurant staff, or staff of two restaurants, is refused', async () => {
  staff = [];
  assert.equal((await post('good', new Uint8Array([1]))).status, 403);
  staff = [VENDOR, OTHER];
  const many = await post('good', new Uint8Array([1]));
  assert.equal(many.status, 403);
  assert.equal(((await many.json()) as { error: string }).error, 'many_vendors');
  assert.equal(stored.size, 0);
});

test('wrong type, empty body and oversized photo are refused before the model is called', async () => {
  assert.equal((await post('good', new Uint8Array([1]), 'application/pdf')).status, 415);
  assert.equal((await post('good', new Uint8Array(0))).status, 400);
  assert.equal((await post('good', new Uint8Array(2 * 1024 * 1024 + 1))).status, 413);
  assert.equal(stored.size, 0);
  assert.equal(aiCalls.length, 0);
});

test('a failed extraction keeps no photo behind and passes the reason on', async () => {
  aiReply = () => Response.json({ error: 'image_too_large' }, { status: 413 });
  const response = await post('good', new Uint8Array([1]));
  assert.equal(response.status, 413);
  assert.equal(((await response.json()) as { error: string }).error, 'image_too_large');
  assert.equal(stored.size, 0);
});

test('a spent neuron allowance keeps the menu worker sentence, and keeps no photo', async () => {
  const said = "The menu reader can't take photos right now. Add the items manually, or try this photo again later.";
  aiReply = () => Response.json({ error: 'quota', detail: '4006: you have used up your daily free allocation', message: said }, { status: 503 });
  const response = await post('good', new Uint8Array([1, 2, 3]));
  assert.equal(response.status, 502);
  const body = (await response.json()) as { error: string; message?: string };
  assert.equal(body.error, 'quota');
  assert.equal(body.message, said);
  assert.equal(stored.size, 0);
});

test('the menu worker refusing the gateway is a 502 that says so, not a 401 for the vendor', async () => {
  aiReply = () => Response.json({ error: 'unauthorized' }, { status: 401 });
  const response = await post('good', new Uint8Array([1, 2, 3]));
  assert.equal(response.status, 502);
  assert.equal(((await response.json()) as { error: string }).error, 'menu_worker_refused_gateway');
});

test('a model outage is a 502, never a 500 with a stack', async () => {
  aiReply = () => new Response('boom', { status: 500 });
  const response = await post('good', new Uint8Array([1]));
  assert.equal(response.status, 502);
  assert.equal(stored.size, 0);
});

test('the owner reads the photo back, another restaurant and a stranger do not, an admin does', async () => {
  const up = (await (await post('good', new Uint8Array([9, 9]))).json()) as { photo_key: string };
  const get = (key: string, token: string | null) =>
    worker.fetch(
      new Request(`https://w.test/photos/${key}`, { headers: token ? { authorization: `Bearer ${token}` } : {} }),
      env(),
    );
  assert.equal((await get(up.photo_key, 'good')).status, 200);
  assert.equal((await get(up.photo_key, null)).status, 401);
  staff = [OTHER];
  assert.equal((await get(up.photo_key, 'good')).status, 403);
  admin = true;
  assert.equal((await get(up.photo_key, 'good')).status, 200);
  assert.equal((await get('menus/../secret', 'good')).status, 404);
});
