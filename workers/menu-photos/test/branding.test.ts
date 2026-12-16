// The logo and cover route against fakes: Supabase over a stubbed fetch and R2
// as an in-memory map. Run with `npm test`.
//
// Kept apart from gateway.test.ts because this route shares none of the menu
// photo machinery: it asks the model nothing, reserves no neurons and keeps no
// draft. What it does share is the bucket and the two prefixes, which is what
// the last two tests here hold down.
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
let allowanceCalls: number;
let allowanceReply: () => Response;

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
  allowanceCalls = 0;
  allowanceReply = () => Response.json({ allowed: true, used: 1, ceiling: 10 });
  realFetch = globalThis.fetch;
  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = String(input);
    const auth = new Headers(init?.headers).get('authorization');
    if (url.endsWith('/auth/v1/user')) {
      return auth === 'Bearer good' ? Response.json({ id: USER }) : new Response('{}', { status: 401 });
    }
    if (url.includes('/rest/v1/vendor_staff')) return Response.json(staff.map((vendor_id) => ({ vendor_id })));
    if (url.endsWith('/rest/v1/rpc/branding_reserve_upload')) {
      allowanceCalls += 1;
      return allowanceReply();
    }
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

const get = (key: string, token: string | null) =>
  worker.fetch(
    new Request(`https://w.test/branding/${key.replace(/^brands\//, '')}`, {
      headers: token ? { authorization: `Bearer ${token}` } : {},
    }),
    env(),
  );

const remove = (key: string, token: string | null) =>
  worker.fetch(
    new Request(`https://w.test/branding/${key.replace(/^brands\//, '')}`, {
      method: 'DELETE',
      headers: token ? { authorization: `Bearer ${token}` } : {},
    }),
    env(),
  );

test('a logo is stored under the vendor and answers its key', async () => {
  const response = await post('logo', 'good', new Uint8Array([4, 5, 6]));
  assert.equal(response.status, 200);
  const body = (await response.json()) as { kind: string; key: string; used_uploads: number; ceiling_uploads: number };
  assert.equal(body.kind, 'logo');
  assert.match(body.key, new RegExp(`^brands/${VENDOR}/[0-9a-f-]{36}\\.png$`));
  assert.deepEqual([...stored.keys()], [body.key]);
  assert.equal(body.used_uploads, 1);
  assert.equal(body.ceiling_uploads, 10);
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
  assert.equal(allowanceCalls, 0, 'a typo asked for the day');
});

test('a stranger, a staff member of two vendors, a wrong type and an oversized picture are all refused', async () => {
  assert.equal((await post('logo', null, new Uint8Array([1]))).status, 401);
  assert.equal((await post('logo', 'bad', new Uint8Array([1]))).status, 401);
  staff = [];
  assert.equal((await post('logo', 'good', new Uint8Array([1]))).status, 403);
  staff = [VENDOR, OTHER];
  // staff of two with no store named: a 400 the dashboard can act on, not a 403
  assert.equal((await post('logo', 'good', new Uint8Array([1]))).status, 400);
  staff = [VENDOR];
  assert.equal((await post('logo', 'good', new Uint8Array([1]), 'application/pdf')).status, 415);
  assert.equal((await post('logo', 'good', new Uint8Array(0))).status, 400);
  assert.equal((await post('logo', 'good', new Uint8Array(2 * 1024 * 1024 + 1))).status, 413);
  assert.equal(stored.size, 0);
  assert.equal(allowanceCalls, 0, 'a refused picture still asked for the day');
});

test('the day is asked for before anything is stored, and a spent day refuses the upload', async () => {
  allowanceReply = () => Response.json({ allowed: false, used: 10, ceiling: 10 });
  const response = await post('logo', 'good', new Uint8Array([1]));
  assert.equal(response.status, 429);
  const body = (await response.json()) as { error: string; used_uploads: number; ceiling_uploads: number };
  assert.equal(body.error, 'branding_quota');
  assert.equal(body.used_uploads, 10);
  assert.equal(body.ceiling_uploads, 10);
  assert.equal(allowanceCalls, 1);
  assert.equal(stored.size, 0, 'a refused upload was stored anyway');
});

test('an allowance that cannot be read fails closed, with nothing stored', async () => {
  allowanceReply = () => new Response('down', { status: 500 });
  const response = await post('logo', 'good', new Uint8Array([1]));
  assert.equal(response.status, 502);
  assert.equal(((await response.json()) as { error: string }).error, 'allowance_unavailable');
  assert.equal(stored.size, 0);
});

test('the owner reads its own picture back, and a stranger cannot', async () => {
  const up = (await (await post('logo', 'good', new Uint8Array([7, 8]))).json()) as { key: string };
  const read = await get(up.key, 'good');
  assert.equal(read.status, 200);
  assert.deepEqual(new Uint8Array(await read.arrayBuffer()), new Uint8Array([7, 8]));
  assert.equal(read.headers.get('cache-control'), 'private, no-store');

  staff = [OTHER];
  assert.equal((await get(up.key, 'good')).status, 403, 'another vendor read the picture');
  staff = [VENDOR];
  assert.equal((await get(up.key, null)).status, 401);
  assert.equal((await get('brands/x/not-a-key.png', 'good')).status, 404);
  const missing = `brands/${VENDOR}/${'0'.repeat(36)}.png`;
  assert.equal((await get(missing, 'good')).status, 404, 'a key that was never stored looked stored');
});

test('the owner removes a picture its row stopped pointing at, and a stranger cannot', async () => {
  const up = (await (await post('logo', 'good', new Uint8Array([1]))).json()) as { key: string };
  staff = [OTHER];
  assert.equal((await remove(up.key, 'good')).status, 403);
  assert.equal(stored.size, 1, 'another vendor deleted the picture');
  staff = [VENDOR];
  assert.equal((await remove(up.key, null)).status, 401);
  const gone = await remove(up.key, 'good');
  assert.equal(gone.status, 204);
  assert.equal(stored.size, 0);
});

test('anyone can read a stored logo at /brand, and the menu photo route will not serve one', async () => {
  const up = (await (await post('logo', 'good', new Uint8Array([7, 8]))).json()) as { key: string };
  const read = await worker.fetch(new Request(`https://w.test/brand/${up.key.replace(/^brands\//, '')}`), env());
  assert.equal(read.status, 200);
  assert.equal(read.headers.get('content-type'), 'image/png');
  assert.equal(read.headers.get('cache-control'), 'public, max-age=31536000, immutable');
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
