// Which store an upload is filed under, for all three upload routes.
//
// The store is never guessed. A login that covers one store acts for it with no
// header, exactly as it always has. A login that covers more than one names the
// store in x-vendor-id, and this worker checks that name against the caller's own
// vendor_staff rows: a store they are not staff of is refused the same way a
// stranger is, so the header is a choice among their own stores and not a way to
// reach someone else's. Naming nothing while covering two is a 400 the dashboard
// can act on, which is what stopped the real multi-store account in its tracks:
// it used to be 403 many_vendors, a refusal with nothing to click.
import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import worker from '../src/index.ts';
import type { Env } from '../src/http.ts';

const VENDOR = '11111111-1111-4111-8111-111111111111';
const OTHER = '22222222-2222-4222-8222-222222222222';
const THIRD = '33333333-3333-4333-8333-333333333333';
const USER = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

let stored: Map<string, { bytes: ArrayBuffer; type: string }>;
let staff: string[];
let realFetch: typeof fetch;
let allowanceCalls: string[];
let modelCalls: number;

function env(): Env {
  return {
    SUPABASE_URL: 'https://db.test',
    SUPABASE_ANON_KEY: 'anon',
    ALLOWED_ORIGIN: 'https://dash.test',
    DAILY_NEURON_BUDGET: '4000',
    OPERATION_NEURON_CEILING: '500',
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
      async fetch() {
        modelCalls += 1;
        return Response.json({ status: 'draft', published: false, items: [{ name: { ar: 'شاورما' } }] });
      },
    },
  };
}

beforeEach(() => {
  stored = new Map();
  staff = [VENDOR];
  allowanceCalls = [];
  modelCalls = 0;
  realFetch = globalThis.fetch;
  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = String(input);
    const auth = new Headers(init?.headers).get('authorization');
    if (url.endsWith('/auth/v1/user')) {
      return auth === 'Bearer good' ? Response.json({ id: USER }) : new Response('{}', { status: 401 });
    }
    if (url.includes('/rest/v1/vendor_staff')) return Response.json(staff.map((vendor_id) => ({ vendor_id })));
    if (url.endsWith('/rest/v1/rpc/item_photo_reserve_upload')) {
      allowanceCalls.push('item_photo_reserve_upload');
      return Response.json({ allowed: true, used: 1, ceiling: 60 });
    }
    if (url.endsWith('/rest/v1/rpc/branding_reserve_upload')) {
      allowanceCalls.push('branding_reserve_upload');
      return Response.json({ allowed: true, used: 1, ceiling: 10 });
    }
    if (url.endsWith('/rest/v1/rpc/menu_ai_reserve')) {
      allowanceCalls.push('menu_ai_reserve');
      return Response.json([{ allowed: true, reserved: 360 }]);
    }
    if (url.endsWith('/rest/v1/rpc/menu_ai_refine')) return Response.json(null);
    throw new Error(`unexpected fetch ${url}`);
  }) as typeof fetch;
});

afterEach(() => {
  globalThis.fetch = realFetch;
});

/** Every upload route, so a rule proven on one is proven on all three. */
const routes = [
  { name: 'item photo', path: '/photos/item', type: 'image/jpeg', prefix: 'menus/', allowance: 'item_photo_reserve_upload' },
  { name: 'menu page', path: '/photos', type: 'image/jpeg', prefix: 'menus/', allowance: 'menu_ai_reserve' },
  { name: 'logo', path: '/branding?kind=logo', type: 'image/png', prefix: 'brands/', allowance: 'branding_reserve_upload' },
] as const;

const post = (route: (typeof routes)[number], store: string | null, token = 'good') =>
  worker.fetch(
    new Request(`https://w.test${route.path}`, {
      method: 'POST',
      headers: {
        'content-type': route.type,
        authorization: `Bearer ${token}`,
        ...(store === null ? {} : { 'x-vendor-id': store }),
      },
      body: new Uint8Array([1, 2, 3]),
    }),
    env(),
  );

test('a login that covers one store acts for it with no header, on every route', async () => {
  for (const route of routes) {
    const response = await post(route, null);
    assert.equal(response.status, 200, `${route.name} refused a single-store login`);
    // the item and branding routes answer `key`, the menu page route `photo_key`
    const body = (await response.json()) as { key?: string; photo_key?: string };
    const key = body.key ?? body.photo_key ?? '';
    assert.match(key, new RegExp(`^${route.prefix}${VENDOR}/`), `${route.name} filed it somewhere else: ${key}`);
  }
  assert.equal(stored.size, 3);
});

test('a login that covers two stores names the one it acts for, and it is filed there', async () => {
  staff = [VENDOR, OTHER];
  for (const route of routes) {
    const response = await post(route, OTHER);
    assert.equal(response.status, 200, `${route.name} refused a store the caller is staff of`);
    const body = (await response.json()) as { key?: string; photo_key?: string };
    const key = body.key ?? body.photo_key ?? '';
    assert.match(key, new RegExp(`^${route.prefix}${OTHER}/`), `${route.name} ignored the store named: ${key}`);
  }
  // and the other one still works, so the choice is a choice and not a lock-in
  staff = [VENDOR, OTHER];
  const back = (await (await post(routes[0], VENDOR)).json()) as { key: string };
  assert.match(back.key, new RegExp(`^menus/${VENDOR}/`));
});

test('covering two stores and naming none is a 400 to act on, before anything is spent', async () => {
  staff = [VENDOR, OTHER];
  for (const route of routes) {
    const response = await post(route, null);
    assert.equal(response.status, 400, `${route.name} did not ask which store`);
    const body = (await response.json()) as { error: string };
    assert.equal(body.error, 'vendor_required');
  }
  assert.equal(stored.size, 0);
  assert.deepEqual(allowanceCalls, [], 'an ambiguous upload asked for the day');
  assert.equal(modelCalls, 0);
});

test('naming a store you are not staff of is refused exactly as a stranger is', async () => {
  // a real store, someone else's
  staff = [VENDOR, OTHER];
  for (const route of routes) {
    const response = await post(route, THIRD);
    assert.equal(response.status, 403, `${route.name} accepted a store the caller is not staff of`);
    assert.equal(((await response.json()) as { error: string }).error, 'not_your_vendor');
  }
  // and a single-store login may not name its neighbour either
  staff = [VENDOR];
  assert.equal((await post(routes[0], OTHER)).status, 403);
  // a stranger, with or without a header, gets the same 403 and nothing else
  staff = [];
  assert.equal((await post(routes[0], null)).status, 403);
  assert.equal((await post(routes[0], VENDOR)).status, 403);
  assert.equal(stored.size, 0);
  assert.deepEqual(allowanceCalls, []);
  assert.equal(modelCalls, 0);
});

test('no token is still 401 whatever the header says', async () => {
  staff = [VENDOR, OTHER];
  const response = await worker.fetch(
    new Request('https://w.test/photos/item', {
      method: 'POST',
      headers: { 'content-type': 'image/jpeg', 'x-vendor-id': OTHER },
      body: new Uint8Array([1]),
    }),
    env(),
  );
  assert.equal(response.status, 401);
});

test('a browser may send the header: the preflight names it', async () => {
  const preflight = await worker.fetch(new Request('https://w.test/photos/item', { method: 'OPTIONS' }), env());
  assert.equal(preflight.status, 204);
  const allowed = (preflight.headers.get('access-control-allow-headers') ?? '').toLowerCase();
  assert.ok(allowed.includes('x-vendor-id'), `preflight does not allow the store header: ${allowed}`);
});
