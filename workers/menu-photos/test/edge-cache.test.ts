// The edge layer in front of the R2 read.
//
// Without it every photo request runs the worker and reads the bucket, which is
// fine while the bytes are large and becomes the whole cost once they are small:
// one thumbnail answers in about 0.16 s of round trip and 0.02 s of transfer.
// With it, a second customer of the same dish is answered from the edge.
//
// Two rules matter more than the speed: a deleted photo must stop being served,
// and the fallback that stands in for a missing thumbnail must never be stored.
import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import worker from '../src/index.ts';
import type { CacheLike, Env } from '../src/http.ts';

const VENDOR = '11111111-1111-4111-8111-111111111111';
const USER = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const KEY = `menus/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.jpg`;
const THUMB = `menus/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.thumb.jpg`;

let stored: Map<string, { bytes: ArrayBuffer; type: string }>;
let edge: Map<string, { body: ArrayBuffer; headers: Record<string, string>; status: number }>;
let r2Reads: string[];
let staff: string[];
let realFetch: typeof fetch;
let itemsPointing: string[];

const fakeCache: CacheLike = {
  async match(request) {
    const hit = edge.get(request.url);
    if (!hit) return undefined;
    return new Response(hit.body, { status: hit.status, headers: hit.headers });
  },
  async put(request, response) {
    edge.set(request.url, {
      body: await response.arrayBuffer(),
      headers: Object.fromEntries(response.headers),
      status: response.status,
    });
  },
  async delete(request) {
    return edge.delete(request.url);
  },
};

function env(): Env {
  return {
    SUPABASE_URL: 'https://db.test',
    SUPABASE_ANON_KEY: 'anon',
    ALLOWED_ORIGIN: 'https://dash.test',
    PHOTO_CACHE: fakeCache,
    MENU_PHOTOS: {
      async put(key, value, options) {
        stored.set(key, { bytes: value, type: options.httpMetadata.contentType });
      },
      async get(key) {
        r2Reads.push(key);
        const hit = stored.get(key);
        if (!hit) return null;
        return { body: new Blob([hit.bytes]).stream(), httpMetadata: { contentType: hit.type }, httpEtag: '"tag-1"' };
      },
      async delete(key) {
        stored.delete(key);
      },
    },
    MENU_AI: {
      async fetch() {
        throw new Error('the public route called the menu reader');
      },
    },
  };
}

beforeEach(() => {
  stored = new Map();
  edge = new Map();
  r2Reads = [];
  staff = [VENDOR];
  itemsPointing = [];
  realFetch = globalThis.fetch;
  globalThis.fetch = (async (input: RequestInfo | URL) => {
    const url = String(input);
    if (url.endsWith('/auth/v1/user')) return Response.json({ id: USER });
    if (url.includes('/rest/v1/vendor_staff')) return Response.json(staff.map((vendor_id) => ({ vendor_id })));
    if (url.includes('/rest/v1/items?')) {
      const asked = decodeURIComponent(url);
      return Response.json(itemsPointing.filter((key) => asked.includes(key)).map(() => ({ id: 'i1' })));
    }
    throw new Error(`unexpected fetch ${url}`);
  }) as typeof fetch;
});

afterEach(() => {
  globalThis.fetch = realFetch;
});

const read = (key: string, headers: Record<string, string> = {}) =>
  worker.fetch(new Request(`https://w.test/menu/${key.replace(/^menus\//, '')}`, { headers }), env());

test('the first read fills the edge and the second never touches the bucket', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1, 2, 3]).buffer, type: 'image/jpeg' });
  const first = await read(KEY);
  assert.equal(first.status, 200);
  assert.deepEqual(r2Reads, [KEY]);
  const second = await read(KEY);
  assert.equal(second.status, 200);
  assert.deepEqual(new Uint8Array(await second.arrayBuffer()), new Uint8Array([1, 2, 3]));
  assert.deepEqual(r2Reads, [KEY], 'the second read went back to R2');
});

test('the browser is given a year and the shared cache a minute', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1]).buffer, type: 'image/jpeg' });
  const response = await read(KEY);
  assert.equal(response.headers.get('cache-control'), 'public, max-age=31536000, immutable');
  // one header, two audiences: the edge reads s-maxage, the browser reads max-age.
  // Written this way the copy the edge hands back still tells the browser a year.
  const cached = [...edge.values()][0];
  assert.equal(cached.headers['cache-control'], 'public, max-age=31536000, immutable, s-maxage=60');
  assert.equal(cached.headers.etag, '"tag-1"');
});

test('a revalidating phone is answered 304 from the edge, with no bucket read', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1]).buffer, type: 'image/jpeg' });
  await read(KEY);
  r2Reads = [];
  const again = await read(KEY, { 'if-none-match': '"tag-1"' });
  assert.equal(again.status, 304);
  assert.equal((await again.arrayBuffer()).byteLength, 0);
  assert.deepEqual(r2Reads, []);
});

test('the fallback for a missing thumbnail is never stored at the edge', async () => {
  stored.set(KEY, { bytes: new Uint8Array([7]).buffer, type: 'image/jpeg' });
  const fallback = await read(THUMB);
  assert.equal(fallback.status, 200);
  assert.equal(fallback.headers.get('x-photo-thumb'), 'missing');
  assert.equal(fallback.headers.get('cache-control'), 'public, max-age=300');
  assert.equal(edge.size, 0, 'the fallback was cached');
  // and once the thumbnail exists, the next read is the real thing
  stored.set(THUMB, { bytes: new Uint8Array([8]).buffer, type: 'image/jpeg' });
  const real = await read(THUMB);
  assert.equal(real.headers.get('x-photo-thumb'), null);
  assert.deepEqual(new Uint8Array(await real.arrayBuffer()), new Uint8Array([8]));
});

test('deleting a photo clears its edge copy and its thumbnail\'s', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1]).buffer, type: 'image/jpeg' });
  stored.set(THUMB, { bytes: new Uint8Array([2]).buffer, type: 'image/jpeg' });
  await read(KEY);
  await read(THUMB);
  assert.equal(edge.size, 2);
  const response = await worker.fetch(
    new Request(`https://w.test/photos/${KEY}`, { method: 'DELETE', headers: { authorization: 'Bearer good' } }),
    env(),
  );
  assert.equal(response.status, 200);
  const body = (await response.json()) as { deleted: boolean; edge_purged: boolean };
  assert.equal(body.deleted, true);
  assert.equal(body.edge_purged, true);
  assert.equal(edge.size, 0, 'a deleted photo is still in the edge cache');
  // and the bucket is empty, so a read now is a 404 rather than a stale picture
  assert.equal((await read(KEY)).status, 404);
});

test('a photo a live item points at is refused, and its edge copy is left alone', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1]).buffer, type: 'image/jpeg' });
  itemsPointing = [KEY];
  await read(KEY);
  const response = await worker.fetch(
    new Request(`https://w.test/photos/${KEY}`, { method: 'DELETE', headers: { authorization: 'Bearer good' } }),
    env(),
  );
  assert.equal(response.status, 409);
  assert.equal(edge.size, 1, 'a refused delete purged the cache anyway');
  assert.equal(stored.has(KEY), true);
});
