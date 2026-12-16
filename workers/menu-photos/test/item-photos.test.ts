// The per-item photo route against fakes: Supabase over a stubbed fetch and R2
// as an in-memory map. Run with `npm test`.
//
// What this route must never do is call the reader: the model exists to turn a
// photographed printed menu into item names and prices, and a dish's own picture
// is set by hand. The fake menu worker below throws, so a call is a failed test
// and not a slow one.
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
let allowanceRpc: string[];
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
    MENU_AI: {
      async fetch() {
        throw new Error('the item photo route called the menu reader');
      },
    },
  };
}

beforeEach(() => {
  stored = new Map();
  staff = [VENDOR];
  allowanceCalls = 0;
  allowanceRpc = [];
  allowanceReply = () => Response.json({ allowed: true, used: 1, ceiling: 60 });
  realFetch = globalThis.fetch;
  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = String(input);
    const auth = new Headers(init?.headers).get('authorization');
    if (url.endsWith('/auth/v1/user')) {
      return auth === 'Bearer good' ? Response.json({ id: USER }) : new Response('{}', { status: 401 });
    }
    if (url.includes('/rest/v1/vendor_staff')) return Response.json(staff.map((vendor_id) => ({ vendor_id })));
    if (url.includes('/rest/v1/rpc/item_photo_reserve_upload')) {
      allowanceCalls += 1;
      allowanceRpc.push('item_photo_reserve_upload');
      return allowanceReply();
    }
    // the branding allowance is a different day and must not be touched here
    if (url.includes('/rest/v1/rpc/branding_reserve_upload')) {
      allowanceRpc.push('branding_reserve_upload');
      return Response.json({ allowed: true, used: 1, ceiling: 10 });
    }
    throw new Error(`unexpected fetch ${url}`);
  }) as typeof fetch;
});

afterEach(() => {
  globalThis.fetch = realFetch;
});

const post = (token: string | null, body: BodyInit | null, type = 'image/jpeg') =>
  worker.fetch(
    new Request('https://w.test/photos/item', {
      method: 'POST',
      headers: { 'content-type': type, ...(token ? { authorization: `Bearer ${token}` } : {}) },
      body,
    }),
    env(),
  );

test('a picture is stored under the vendor and answers its key, with no draft', async () => {
  const response = await post('good', new Uint8Array([1, 2, 3]));
  assert.equal(response.status, 200);
  const body = (await response.json()) as {
    kind: string;
    key: string;
    used_uploads: number;
    ceiling_uploads: number;
    draft?: unknown;
  };
  assert.equal(body.kind, 'item');
  assert.match(body.key, new RegExp(`^menus/${VENDOR}/[0-9a-f-]{36}\\.jpg$`));
  assert.equal(body.draft, undefined, 'the route answered a draft, so it read the page');
  assert.deepEqual([...stored.keys()], [body.key]);
  assert.equal(body.used_uploads, 1);
  assert.equal(body.ceiling_uploads, 60);
  assert.deepEqual(allowanceRpc, ['item_photo_reserve_upload']);
});

test('a replaced picture is a new address, so nothing serves the old one', async () => {
  const first = (await (await post('good', new Uint8Array([1]))).json()) as { key: string };
  const second = (await (await post('good', new Uint8Array([2]))).json()) as { key: string };
  assert.notEqual(second.key, first.key);
  assert.equal(stored.size, 2);
  assert.deepEqual(new Uint8Array((await stored.get(second.key))!.bytes), new Uint8Array([2]));
});

test('a stranger, a staff member of two vendors, a wrong type and an oversized picture are all refused', async () => {
  assert.equal((await post(null, new Uint8Array([1]))).status, 401);
  assert.equal((await post('bad', new Uint8Array([1]))).status, 401);
  staff = [];
  assert.equal((await post('good', new Uint8Array([1]))).status, 403);
  staff = [VENDOR, OTHER];
  // staff of two with no store named is a 400 the dashboard can fix, not a 403
  assert.equal((await post('good', new Uint8Array([1]))).status, 400);
  staff = [VENDOR];
  assert.equal((await post('good', new Uint8Array([1]), 'application/pdf')).status, 415);
  assert.equal((await post('good', new Uint8Array(0))).status, 400);
  assert.equal((await post('good', new Uint8Array(2 * 1024 * 1024 + 1))).status, 413);
  assert.equal(stored.size, 0);
  assert.equal(allowanceCalls, 0, 'a refused picture still asked for the day');
});

test('the day is asked for before anything is stored, and a spent day refuses the upload', async () => {
  allowanceReply = () => Response.json({ allowed: false, used: 60, ceiling: 60 });
  const response = await post('good', new Uint8Array([1]));
  assert.equal(response.status, 429);
  const body = (await response.json()) as { error: string; used_uploads: number; ceiling_uploads: number };
  assert.equal(body.error, 'item_photo_quota');
  assert.equal(body.used_uploads, 60);
  assert.equal(body.ceiling_uploads, 60);
  assert.equal(allowanceCalls, 1);
  assert.equal(stored.size, 0, 'a refused upload was stored anyway');
});

test('an allowance that cannot be read fails closed, with nothing stored', async () => {
  allowanceReply = () => new Response('down', { status: 500 });
  const response = await post('good', new Uint8Array([1]));
  assert.equal(response.status, 502);
  assert.equal(((await response.json()) as { error: string }).error, 'allowance_unavailable');
  assert.equal(stored.size, 0);
});

test('the picture reads at the public menu route the customer app uses', async () => {
  const up = (await (await post('good', new Uint8Array([7, 8]))).json()) as { key: string };
  const read = await worker.fetch(
    new Request(`https://w.test/menu/${up.key.replace(/^menus\//, '')}`),
    env(),
  );
  assert.equal(read.status, 200);
  assert.equal(read.headers.get('content-type'), 'image/jpeg');
  assert.equal(read.headers.get('cache-control'), 'public, max-age=31536000, immutable');
  assert.deepEqual(new Uint8Array(await read.arrayBuffer()), new Uint8Array([7, 8]));

  // the owner's own read, which is the check the dashboard makes before it
  // queues the key on an item
  const owner = await worker.fetch(
    new Request(`https://w.test/photos/${up.key}`, { headers: { authorization: 'Bearer good' } }),
    env(),
  );
  assert.equal(owner.status, 200);
  staff = [OTHER];
  const stranger = await worker.fetch(
    new Request(`https://w.test/photos/${up.key}`, { headers: { authorization: 'Bearer good' } }),
    env(),
  );
  assert.equal(stranger.status, 403, 'another vendor read the picture');
});

test('the public read carries the object tag and answers 304 when the phone already has it', async () => {
  const up = (await (await post('good', new Uint8Array([5, 6]))).json()) as { key: string };
  // the same env, with an object that has a tag and honours the conditional ask
  const tagged: Env = {
    ...env(),
    MENU_PHOTOS: {
      ...env().MENU_PHOTOS,
      async get(key: string, options?: { onlyIf?: Headers }) {
        const hit = stored.get(key);
        if (!hit) return null;
        const tag = '"etag-for-tests"';
        if (options?.onlyIf?.get('if-none-match') === tag) return { body: null, httpEtag: tag };
        return { body: new Blob([hit.bytes]).stream(), httpMetadata: { contentType: hit.type }, httpEtag: tag };
      },
    },
  };
  const url = `https://w.test/menu/${up.key.replace(/^menus\//, '')}`;
  const first = await worker.fetch(new Request(url), tagged);
  assert.equal(first.status, 200);
  assert.equal(first.headers.get('etag'), '"etag-for-tests"');
  const second = await worker.fetch(new Request(url, { headers: { 'if-none-match': '"etag-for-tests"' } }), tagged);
  assert.equal(second.status, 304);
  assert.equal((await second.arrayBuffer()).byteLength, 0, 'a 304 carried bytes');
});
