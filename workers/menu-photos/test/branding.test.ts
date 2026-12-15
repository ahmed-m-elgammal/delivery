// The logo and cover route against fakes: Supabase over a stubbed fetch and R2
// as an in-memory map. Run with `npm test`.
//
// Kept apart from gateway.test.ts because this route shares none of the menu
// photo machinery: it asks the model nothing, reserves no neurons and keeps no
// draft. What it does share is the bucket and the two prefixes, which is what
// the last test here holds down.
import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import worker from '../src/index.ts';
import type { Env } from '../src/http.ts';

const VENDOR = '11111111-1111-4111-8111-111111111111';
const OTHER = '22222222-2222-4222-8222-222222222222';
const USER = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

let stored: Map<string, { bytes: ArrayBuffer; type: string }>;
let staff: string[];
let realFetch: typeof fetch;

function env(): Env {
  return {
    SUPABASE_URL: 'https://db.test',
    SUPABASE_ANON_KEY: 'anon',
    ALLOWED_ORIGIN: 'https://dash.test',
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
    // This route must never reach the model; a call here fails the test.
    MENU_AI: {
      async fetch() {
        throw new Error('the branding route called the menu worker');
      },
    },
  };
}

beforeEach(() => {
  stored = new Map();
  staff = [VENDOR];
  realFetch = globalThis.fetch;
  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = String(input);
    const auth = new Headers(init?.headers).get('authorization');
    if (url.endsWith('/auth/v1/user')) {
      return auth === 'Bearer good' ? Response.json({ id: USER }) : new Response('{}', { status: 401 });
    }
    if (url.includes('/rest/v1/vendor_staff')) return Response.json(staff.map((vendor_id) => ({ vendor_id })));
    throw new Error(`unexpected fetch ${url}`);
  }) as typeof fetch;
});

afterEach(() => {
  globalThis.fetch = realFetch;
});

const post = (kind: string | null, token: string | null, body: BodyInit | null, type = 'image/png') =>
  worker.fetch(
    new Request(`https://w.test/branding${kind === null ? '' : `?kind=${kind}`}`, {
      method: 'POST',
      headers: { 'content-type': type, ...(token ? { authorization: `Bearer ${token}` } : {}) },
      body,
    }),
    env(),
  );

test('a logo is stored under the vendor and answers its key', async () => {
  const response = await post('logo', 'good', new Uint8Array([4, 5, 6]));
  assert.equal(response.status, 200);
  const body = (await response.json()) as { kind: string; key: string };
  assert.equal(body.kind, 'logo');
  assert.match(body.key, new RegExp(`^brands/${VENDOR}/[0-9a-f-]{36}\\.png$`));
  assert.deepEqual([...stored.keys()], [body.key]);
  assert.equal(response.headers.get('access-control-allow-origin'), 'https://dash.test');
});

test('a cover is a second slot: same prefix, its own key, and it does not replace the logo', async () => {
  const logo = (await (await post('logo', 'good', new Uint8Array([1]))).json()) as { key: string };
  const cover = (await (await post('cover', 'good', new Uint8Array([2]))).json()) as { key: string };
  assert.equal(cover.kind, 'cover');
  assert.match(cover.key, new RegExp(`^brands/${VENDOR}/[0-9a-f-]{36}\\.png$`));
  assert.notEqual(cover.key, logo.key);
  assert.equal(stored.size, 2);
});

test('a kind that is not logo or cover is refused before anything is stored', async () => {
  for (const kind of [null, '', 'banner', 'LOGO']) {
    const response = await post(kind, 'good', new Uint8Array([1]));
    assert.equal(response.status, 400);
    assert.equal(((await response.json()) as { error: string }).error, 'invalid_kind');
  }
  assert.equal(stored.size, 0);
});

test('a stranger, a staff member of two vendors, a wrong type and an oversized picture are all refused', async () => {
  assert.equal((await post('logo', null, new Uint8Array([1]))).status, 401);
  assert.equal((await post('logo', 'bad', new Uint8Array([1]))).status, 401);
  staff = [];
  assert.equal((await post('logo', 'good', new Uint8Array([1]))).status, 403);
  staff = [VENDOR, OTHER];
  assert.equal((await post('logo', 'good', new Uint8Array([1]))).status, 403);
  staff = [VENDOR];
  assert.equal((await post('logo', 'good', new Uint8Array([1]), 'application/pdf')).status, 415);
  assert.equal((await post('logo', 'good', new Uint8Array(0))).status, 400);
  assert.equal((await post('logo', 'good', new Uint8Array(2 * 1024 * 1024 + 1))).status, 413);
  assert.equal(stored.size, 0);
});

test('anyone can read a stored logo at /brand, and the menu photo route will not serve one', async () => {
  const up = (await (await post('logo', 'good', new Uint8Array([7, 8]))).json()) as { key: string };
  const read = await worker.fetch(new Request(`https://w.test/brand/${up.key.replace(/^brands\//, '')}`), env());
  assert.equal(read.status, 200);
  assert.equal(read.headers.get('content-type'), 'image/png');
  assert.equal(read.headers.get('cache-control'), 'public, max-age=86400');
  assert.deepEqual(new Uint8Array(await read.arrayBuffer()), new Uint8Array([7, 8]));

  // the key pattern is the fence on a route that carries no token, and the two
  // prefixes are not interchangeable in either direction
  assert.equal((await worker.fetch(new Request('https://w.test/brand/../secrets.png'), env())).status, 404);
  assert.equal((await worker.fetch(new Request(`https://w.test/brand/${VENDOR}/not-a-key.png`), env())).status, 404);
  const asPhoto = await worker.fetch(
    new Request(`https://w.test/photos/${up.key}`, { headers: { authorization: 'Bearer good' } }),
    env(),
  );
  assert.equal(asPhoto.status, 404, 'a logo was served by the owner-only menu photo route');
});
