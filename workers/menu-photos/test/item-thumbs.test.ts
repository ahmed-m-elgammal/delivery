// The thumbnail beside an item photo, and removing a photo for good.
//
// Every slot in both apps is 84 logical pixels or less, so the dashboard sends
// the 1200 px picture and a 256 px thumbnail in one request and this route stores
// both. The thumbnail's key is derived from the photo's key, so no row in the
// database learns about it: the item still points at one key.
import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import worker from '../src/index.ts';
import type { Env } from '../src/http.ts';

const VENDOR = '11111111-1111-4111-8111-111111111111';
const OTHER = '22222222-2222-4222-8222-222222222222';
const USER = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const KEY = `menus/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.jpg`;
const THUMB = `menus/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.thumb.jpg`;

let stored: Map<string, { bytes: ArrayBuffer; type: string }>;
let staff: string[];
let realFetch: typeof fetch;
let itemsPointing: string[];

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
  itemsPointing = [];
  realFetch = globalThis.fetch;
  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    const url = String(input);
    const auth = new Headers(init?.headers).get('authorization');
    if (url.endsWith('/auth/v1/user')) {
      return auth === 'Bearer good' ? Response.json({ id: USER }) : new Response('{}', { status: 401 });
    }
    if (url.includes('/rest/v1/vendor_staff')) return Response.json(staff.map((vendor_id) => ({ vendor_id })));
    if (url.includes('/rest/v1/rpc/item_photo_reserve_upload')) {
      return Response.json({ allowed: true, used: 1, ceiling: 60 });
    }
    if (url.includes('/rest/v1/items?')) {
      // what the delete guard asks: is a live item still pointing at this key
      const asked = decodeURIComponent(url);
      return Response.json(itemsPointing.filter((key) => asked.includes(key)).map(() => ({ id: 'i1' })));
    }
    throw new Error(`unexpected fetch ${url}`);
  }) as typeof fetch;
});

afterEach(() => {
  globalThis.fetch = realFetch;
});

const post = (path: string, body: BodyInit | null, type: string, token: string | null = 'good') =>
  worker.fetch(
    new Request(`https://w.test${path}`, {
      method: 'POST',
      headers: { 'content-type': type, ...(token ? { authorization: `Bearer ${token}` } : {}) },
      body,
    }),
    env(),
  );

const remove = (key: string, token: string | null = 'good') =>
  worker.fetch(
    new Request(`https://w.test/photos/${key}`, {
      method: 'DELETE',
      headers: token ? { authorization: `Bearer ${token}` } : {},
    }),
    env(),
  );

test('one request carrying the picture and its thumbnail stores both, under derived keys', async () => {
  const form = new FormData();
  form.set('photo', new File([new Uint8Array([1, 2, 3, 4])], 'dish.jpg', { type: 'image/jpeg' }));
  form.set('thumb', new File([new Uint8Array([9, 9])], 'dish.thumb.jpg', { type: 'image/jpeg' }));
  const response = await worker.fetch(
    new Request('https://w.test/photos/item', {
      method: 'POST',
      headers: { authorization: 'Bearer good' },
      body: form,
    }),
    env(),
  );
  assert.equal(response.status, 200);
  const body = (await response.json()) as { key: string; thumb_key: string | null; used_uploads: number };
  assert.match(body.key, new RegExp(`^menus/${VENDOR}/[0-9a-f-]{36}\\.jpg$`));
  assert.equal(body.thumb_key, body.key.replace(/\.jpg$/, '.thumb.jpg'));
  assert.equal(body.used_uploads, 1, 'two sizes cost the account one upload');
  assert.deepEqual([...stored.keys()].sort(), [body.key, body.thumb_key].sort());
  assert.deepEqual(new Uint8Array(stored.get(body.thumb_key!)!.bytes), new Uint8Array([9, 9]));
});

test('a request with only a picture still works and answers no thumbnail', async () => {
  const response = await post('/photos/item', new Uint8Array([1, 2]), 'image/jpeg');
  assert.equal(response.status, 200);
  const body = (await response.json()) as { key: string; thumb_key: string | null };
  assert.equal(body.thumb_key, null);
  assert.deepEqual([...stored.keys()], [body.key]);
});

test('a thumbnail that is not a JPEG is refused before anything is stored', async () => {
  const form = new FormData();
  form.set('photo', new File([new Uint8Array([1])], 'dish.jpg', { type: 'image/jpeg' }));
  form.set('thumb', new File([new Uint8Array([1])], 'dish.png', { type: 'image/png' }));
  const response = await worker.fetch(
    new Request('https://w.test/photos/item', {
      method: 'POST',
      headers: { authorization: 'Bearer good' },
      body: form,
    }),
    env(),
  );
  assert.equal(response.status, 415);
  assert.equal(((await response.json()) as { field: string }).field, 'thumb');
  assert.equal(stored.size, 0);
});

test('an oversized thumbnail is refused, because it is meant to be small', async () => {
  const form = new FormData();
  form.set('photo', new File([new Uint8Array([1])], 'dish.jpg', { type: 'image/jpeg' }));
  form.set('thumb', new File([new Uint8Array(96 * 1024 + 1)], 'dish.thumb.jpg', { type: 'image/jpeg' }));
  const response = await worker.fetch(
    new Request('https://w.test/photos/item', {
      method: 'POST',
      headers: { authorization: 'Bearer good' },
      body: form,
    }),
    env(),
  );
  assert.equal(response.status, 413);
  assert.equal(((await response.json()) as { error: string }).error, 'thumb_too_large');
  assert.equal(stored.size, 0);
});

test('the owner fills in a thumbnail for a photo already in the bucket', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1, 2, 3]).buffer, type: 'image/jpeg' });
  const response = await post(`/photos/thumb?key=${encodeURIComponent(KEY)}`, new Uint8Array([7, 7, 7]), 'image/jpeg');
  assert.equal(response.status, 200);
  const body = (await response.json()) as { thumb_key: string };
  assert.equal(body.thumb_key, THUMB);
  assert.deepEqual(new Uint8Array(stored.get(THUMB)!.bytes), new Uint8Array([7, 7, 7]));
});

test('a thumbnail for someone else\'s photo, or for a photo that is not there, is refused', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1]).buffer, type: 'image/jpeg' });
  const foreign = `menus/${OTHER}/6f1d6c2e-0000-4000-8000-000000000002.jpg`;
  assert.equal((await post(`/photos/thumb?key=${encodeURIComponent(foreign)}`, new Uint8Array([1]), 'image/jpeg')).status, 403);
  const missing = `menus/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000003.jpg`;
  assert.equal((await post(`/photos/thumb?key=${encodeURIComponent(missing)}`, new Uint8Array([1]), 'image/jpeg')).status, 404);
  assert.equal(stored.has(THUMB), false);
});

test('the public route serves a thumbnail at its own address', async () => {
  stored.set(THUMB, { bytes: new Uint8Array([5, 5]).buffer, type: 'image/jpeg' });
  const read = await worker.fetch(new Request(`https://w.test/menu/${THUMB.replace(/^menus\//, '')}`), env());
  assert.equal(read.status, 200);
  assert.equal(read.headers.get('content-type'), 'image/jpeg');
  assert.deepEqual(new Uint8Array(await read.arrayBuffer()), new Uint8Array([5, 5]));
});

test('deleting a photo removes it and its thumbnail', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1]).buffer, type: 'image/jpeg' });
  stored.set(THUMB, { bytes: new Uint8Array([2]).buffer, type: 'image/jpeg' });
  const response = await remove(KEY);
  assert.equal(response.status, 200);
  const body = (await response.json()) as { deleted: boolean; thumb_key: string };
  assert.equal(body.deleted, true);
  assert.equal(body.thumb_key, THUMB);
  assert.equal(stored.size, 0);
});

test('a photo a live item still points at is not deleted', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1]).buffer, type: 'image/jpeg' });
  itemsPointing = [KEY];
  const response = await remove(KEY);
  assert.equal(response.status, 409);
  assert.equal(((await response.json()) as { error: string }).error, 'photo_in_use');
  assert.equal(stored.has(KEY), true, 'a refused delete removed the object anyway');
});

test('a stranger, or another vendor\'s key, cannot delete anything', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1]).buffer, type: 'image/jpeg' });
  assert.equal((await remove(KEY, null)).status, 401);
  staff = [OTHER];
  assert.equal((await remove(KEY)).status, 403);
  assert.equal(stored.has(KEY), true);
});

test('a thumbnail that is not there yet serves the full picture rather than a broken slot', async () => {
  stored.set(KEY, { bytes: new Uint8Array([1, 2, 3]).buffer, type: 'image/jpeg' });
  const read = await worker.fetch(new Request(`https://w.test/menu/${THUMB.replace(/^menus\//, '')}`), env());
  assert.equal(read.status, 200);
  assert.equal(read.headers.get('x-photo-thumb'), 'missing');
  assert.equal(read.headers.get('cache-control'), 'public, max-age=300');
  assert.deepEqual(new Uint8Array(await read.arrayBuffer()), new Uint8Array([1, 2, 3]));
});
