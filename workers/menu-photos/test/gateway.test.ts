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
let rpcCalls: Array<{ name: string; body: Record<string, unknown> }>;
let aiPaths: string[];
let reserveReply: () => Response;
let refineReply: () => Response;

function env(withSecret = true): Env {
  return {
    SUPABASE_URL: 'https://db.test',
    SUPABASE_ANON_KEY: 'anon',
    ALLOWED_ORIGIN: 'https://dash.test',
    DAILY_NEURON_BUDGET: '4000',
    OPERATION_NEURON_CEILING: '500',
    TRANSLATE_ROUTE: 'on',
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
        aiPaths.push(new URL(request.url).pathname);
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
  rpcCalls = [];
  aiPaths = [];
  reserveReply = () => Response.json([{ allowed: true, reserved: 360 }]);
  refineReply = () => Response.json(null);
  realFetch = globalThis.fetch;
  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = String(input);
    const auth = new Headers(init?.headers).get('authorization');
    if (url.endsWith('/auth/v1/user')) {
      return auth === 'Bearer good' ? Response.json({ id: USER }) : new Response('{}', { status: 401 });
    }
    if (url.includes('/rest/v1/vendor_staff')) return Response.json(staff.map((vendor_id) => ({ vendor_id })));
    if (url.endsWith('/rest/v1/rpc/is_admin')) return Response.json(admin);
    for (const name of ['menu_ai_reserve', 'menu_ai_refine']) {
      if (url.endsWith(`/rest/v1/rpc/${name}`)) {
        rpcCalls.push({ name, body: JSON.parse(String(init?.body ?? '{}')) as Record<string, unknown> });
        return name === 'menu_ai_reserve' ? reserveReply() : refineReply();
      }
    }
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

test('signed in but not restaurant staff is refused, and staff of two is asked which one', async () => {
  staff = [];
  assert.equal((await post('good', new Uint8Array([1]))).status, 403);
  staff = [VENDOR, OTHER];
  const many = await post('good', new Uint8Array([1]));
  assert.equal(many.status, 400);
  assert.equal(((await many.json()) as { error: string }).error, 'vendor_required');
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

test('a photo reserves the worst case before the model is called, then bills what it cost', async () => {
  aiReply = () => Response.json({ status: 'draft', usage: { input: 2000, output: 1200 }, items: [{ name: { ar: 'شاورما' } }] });
  const response = await post('good', new Uint8Array([1, 2, 3]));
  assert.equal(response.status, 200);
  const reserve = rpcCalls.find((call) => call.name === 'menu_ai_reserve');
  assert.ok(reserve, 'nothing was reserved before the call');
  assert.equal(reserve!.body.p_worst_neurons, 360, 'the reservation is not the worst dense page');
  assert.equal(reserve!.body.p_ceiling_neurons, 4000, 'the ceiling did not come from the worker vars');
  // The ledger is keyed on auth.uid() (0117): the account is the signed-in user.
  // Sending the restaurant id instead is refused by the function with 42501, and
  // that is what answered 502 budget_unavailable to every upload on the test
  // project, so this line is the contract, not a detail.
  assert.equal(reserve!.body.p_account, USER, 'the reservation is charged to the restaurant, not the signed-in user');
  assert.notEqual(reserve!.body.p_account, VENDOR, 'the vendor id went on the wire where the ledger checks the user id');
  assert.equal(rpcCalls.findIndex((call) => call.name === 'menu_ai_reserve') < rpcCalls.findIndex((call) => call.name === 'menu_ai_refine'), true);
  // 2000 input tokens at 31,876/M plus 1200 output at 50,488/M, to the milli-neuron
  const refineCall = rpcCalls.find((call) => call.name === 'menu_ai_refine')!;
  assert.equal(refineCall.body.p_actual_neurons, 124.338);
  assert.equal(refineCall.body.p_account, USER, 'the refinement is charged to the restaurant, not the signed-in user');
  const body = (await response.json()) as { usage_neurons: number };
  assert.equal(body.usage_neurons, 124.338);
});

test('a refused reservation is a quota 429, and the model is never called', async () => {
  reserveReply = () => Response.json([{ allowed: false, reserved: 3900 }]);
  const response = await post('good', new Uint8Array([1, 2, 3]));
  assert.equal(response.status, 429);
  const body = (await response.json()) as { error: string; used_neurons: number; ceiling_neurons: number };
  assert.equal(body.error, 'quota');
  assert.equal(body.used_neurons, 3900);
  assert.equal(body.ceiling_neurons, 4000);
  assert.deepEqual(aiCalls, [], 'the model was called after the day was already spent');
  assert.equal(stored.size, 0, 'a refused photo was stored');
});

test('a ledger that cannot be read fails closed, with no model call', async () => {
  reserveReply = () => new Response('down', { status: 500 });
  const response = await post('good', new Uint8Array([1, 2, 3]));
  assert.equal(response.status, 502);
  assert.equal(((await response.json()) as { error: string }).error, 'budget_unavailable');
  assert.deepEqual(aiCalls, []);
  assert.equal(stored.size, 0);
});

test('a draft that reports no token counts leaves the reservation standing', async () => {
  const response = await post('good', new Uint8Array([1, 2, 3]));
  assert.equal(response.status, 200);
  assert.equal(rpcCalls.some((call) => call.name === 'menu_ai_refine'), false, 'a missing count was billed as zero');
  assert.equal(((await response.json()) as { usage_neurons: unknown }).usage_neurons, null);
});

test('a failed refinement does not fail an upload that already produced a draft', async () => {
  refineReply = () => new Response('down', { status: 500 });
  aiReply = () => Response.json({ status: 'draft', usage: { input: 10, output: 10 }, items: [{ name: { ar: 'شاورما' } }] });
  const response = await post('good', new Uint8Array([1, 2, 3]));
  assert.equal(response.status, 200);
  assert.equal(stored.size, 1);
});

const postTranslate = (token: string | null, body: unknown) =>
  worker.fetch(
    new Request('https://w.test/translate', {
      method: 'POST',
      headers: { 'content-type': 'application/json', ...(token ? { authorization: `Bearer ${token}` } : {}) },
      body: JSON.stringify(body),
    }),
    env(),
  );

test('a translation reserves before the call and bills the tokens the model reported', async () => {
  aiReply = () => Response.json({ from: 'ar', to: 'en', translation: 'Pania', usage: { input: 198, output: 4 } });
  const response = await postTranslate('good', { text: 'بانية' });
  assert.equal(response.status, 200);
  assert.deepEqual(aiPaths, ['/translate'], 'the gateway did not forward to the menu worker translate route');
  const reserveCall = rpcCalls.find((call) => call.name === 'menu_ai_reserve');
  assert.ok(reserveCall, 'nothing was reserved before the translation');
  assert.equal(reserveCall!.body.p_worst_neurons, 27, 'the reservation is not the worst case for one translation');
  assert.equal(reserveCall!.body.p_account, USER, 'the translation is charged to the restaurant, not the signed-in user');
  assert.notEqual(reserveCall!.body.p_account, VENDOR, 'the vendor id went on the wire where the ledger checks the user id');
  assert.equal(rpcCalls.find((call) => call.name === 'menu_ai_refine')!.body.p_actual_neurons, 6.513);
  const body = (await response.json()) as { translation: string; usage_neurons: number };
  assert.equal(body.translation, 'Pania');
  assert.equal(body.usage_neurons, 6.513);
});

test('a spent day refuses a translation before the model is called, in words a vendor can act on', async () => {
  reserveReply = () => Response.json([{ allowed: false, reserved: 4000 }]);
  const response = await postTranslate('good', { text: 'بانية' });
  assert.equal(response.status, 429);
  const body = (await response.json()) as { error: string; message: string };
  assert.equal(body.error, 'quota');
  assert.match(body.message, /translated as much as it can today/);
  assert.match(body.message, /Type the rest in by hand/);
  // The sentence Ali read and approved: "try again later". The day is a UTC day
  // and ends at 2am in Cairo, so "tomorrow" promised a wait that is not real.
  assert.match(body.message, /try again later\.$/);
  assert.doesNotMatch(body.message, /tomorrow/);
  assert.deepEqual(aiPaths, [], 'the model was called after the day was already spent');
});

test('an unreadable ledger fails a translation closed, with no model call', async () => {
  reserveReply = () => new Response('down', { status: 500 });
  const response = await postTranslate('good', { text: 'بانية' });
  assert.equal(response.status, 502);
  assert.equal(((await response.json()) as { error: string }).error, 'budget_unavailable');
  assert.deepEqual(aiPaths, []);
});

test('a translation that reports no token counts leaves its reservation standing', async () => {
  aiReply = () => Response.json({ from: 'ar', to: 'en', translation: 'Pania' });
  const response = await postTranslate('good', { text: 'بانية' });
  assert.equal(response.status, 200);
  assert.equal(rpcCalls.some((call) => call.name === 'menu_ai_refine'), false, 'a missing count was billed as zero');
  assert.equal(((await response.json()) as { usage_neurons: unknown }).usage_neurons, null);
});

test('text that is too long, an empty text, or no sign-in is refused before anything is reserved', async () => {
  assert.equal((await postTranslate('good', { text: 'x'.repeat(601) })).status, 413);
  assert.equal((await postTranslate('good', { text: '   ' })).status, 400);
  assert.equal((await postTranslate('good', { to: 'fr', text: 'بانية' })).status, 400);
  assert.equal((await postTranslate(null, { text: 'بانية' })).status, 401);
  assert.deepEqual(rpcCalls, [], 'a refused request still reserved the day');
  assert.deepEqual(aiPaths, []);
});

test('the translate route is dark until it is switched on, and reserves nothing while it is', async () => {
  const off = { ...env(), TRANSLATE_ROUTE: 'off' };
  const response = await worker.fetch(
    new Request('https://w.test/translate', {
      method: 'POST',
      headers: { 'content-type': 'application/json', authorization: 'Bearer good' },
      body: JSON.stringify({ text: 'بانية' }),
    }),
    off,
  );
  assert.equal(response.status, 501);
  assert.equal(((await response.json()) as { error: string }).error, 'translate_not_enabled');
  assert.deepEqual(rpcCalls, [], 'a dark route still reserved the day');
  assert.deepEqual(aiPaths, [], 'a dark route still called the model');
});

test('anyone can read a stored menu photo at /menu, and only a key the gateway wrote', async () => {
  await post('good', new Uint8Array([1, 2, 3]));
  const key = [...stored.keys()][0]!;
  const path = `/menu/${key.replace(/^menus\//, '')}`;
  const read = await worker.fetch(new Request(`https://w.test${path}`), env());
  assert.equal(read.status, 200);
  assert.equal(read.headers.get('content-type'), 'image/jpeg');
  assert.equal(read.headers.get('cache-control'), 'public, max-age=31536000, immutable');
  assert.deepEqual(new Uint8Array(await read.arrayBuffer()), new Uint8Array([1, 2, 3]));
  // no token was sent: a menu photo is public content
  assert.equal((await worker.fetch(new Request('https://w.test/menu/../secrets'), env())).status, 404);
  assert.equal((await worker.fetch(new Request(`https://w.test/menu/${VENDOR}/not-a-key`), env())).status, 404);
  assert.equal((await worker.fetch(new Request(`https://w.test/menu/${VENDOR}/${'0'.repeat(36)}.jpg`), env())).status, 404);
});

test('a missing thumbnail serves the original, whatever type it was uploaded as', async () => {
  // the original keeps the extension of the type it was uploaded as, and the
  // thumbnail key does not carry it: asking only for .jpg left a png or webp
  // photo as a broken tile, which is the one thing this fallback exists to avoid
  const id = '44444444-4444-4444-8444-444444444444';
  stored.set(`menus/${VENDOR}/${id}.png`, { bytes: new Uint8Array([137, 80, 78, 71]).buffer, type: 'image/png' });
  const read = await worker.fetch(new Request(`https://w.test/menu/${VENDOR}/${id}.thumb.jpg`), env());
  assert.equal(read.status, 200);
  assert.equal(read.headers.get('content-type'), 'image/png');
  assert.equal(read.headers.get('x-photo-thumb'), 'missing');
  // and a thumbnail that is there is still the thumbnail, never the original
  stored.set(`menus/${VENDOR}/${id}.thumb.jpg`, { bytes: new Uint8Array([1]).buffer, type: 'image/jpeg' });
  const thumb = await worker.fetch(new Request(`https://w.test/menu/${VENDOR}/${id}.thumb.jpg`), env());
  assert.equal(thumb.status, 200);
  assert.equal(thumb.headers.get('x-photo-thumb'), null);
});
