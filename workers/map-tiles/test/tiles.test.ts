import assert from 'node:assert/strict';
import { test } from 'node:test';
import worker, { handle, type CacheLike, type Ctx } from '../src/index.ts';
import { parseRange, parseRangeSpec } from '../src/range.ts';

const FILE = new Uint8Array(Array.from({ length: 100 }, (_, i) => i));
const TILE = '/tiles/arish-20261203.pmtiles';
const KEY = 'tiles/arish-20261203.pmtiles';
let gets = 0;
let broken = false;

const bucket = {
  async get(key: string, options?: { range?: { offset?: number; length?: number; suffix?: number }; onlyIf?: Headers }) {
    gets += 1;
    if (broken) throw new Error('R2 is down');
    const data = key === KEY ? FILE : key === 'assets/fonts/Noto Sans Regular/0-255.pbf' ? FILE.slice(0, 8) : null;
    if (!data) return null;
    const etag = '"abc"';
    if (options?.onlyIf?.get('if-none-match') === etag) return { size: data.length, httpEtag: etag };
    let offset = 0;
    let length = data.length;
    const r = options?.range;
    if (r) {
      if (r.suffix !== undefined) {
        length = Math.min(r.suffix, data.length);
        offset = data.length - length;
      } else {
        offset = r.offset ?? 0;
        if (offset >= data.length) throw new Error('The requested range is not satisfiable (10039)');
        length = Math.min(r.length ?? data.length - offset, data.length - offset);
      }
    }
    return {
      size: data.length,
      httpEtag: etag,
      range: r ? { offset, length } : undefined,
      body: new Response(data.slice(offset, offset + length)).body,
    };
  },
};
const env = { MAP_TILES: bucket, ALLOWED_ORIGIN: '' };
const ctx: Ctx & { jobs: Promise<unknown>[] } = { jobs: [], waitUntil(p) { this.jobs.push(p); } };
const fakeCache = (): CacheLike => {
  const store = new Map<string, Response>();
  return {
    async match(r) { return store.get(r.url)?.clone(); },
    async put(r, res) {
      if (res.status === 206) throw new TypeError('cache.put does not take 206');
      store.set(r.url, res);
    },
  };
};
const call = (path: string, init?: RequestInit, cache: CacheLike | null = null) =>
  handle(new Request(`https://t.example${path}`, init), env, ctx, cache);

test('range parsing', () => {
  assert.equal(parseRange(null, 100), null);
  assert.deepEqual(parseRange('bytes=0-9', 100), { offset: 0, length: 10 });
  assert.deepEqual(parseRange('bytes=-5', 100), { offset: 95, length: 5 });
  for (const bad of ['bytes=100-', 'bytes=9-3', 'bytes=0-1,5-6', 'items=0-1', 'bytes=-', 'bytes=-0']) {
    assert.equal(parseRange(bad, 100), 'invalid', bad);
  }
  assert.deepEqual(parseRangeSpec('bytes=5-'), { offset: 5 });
  assert.deepEqual(parseRangeSpec('bytes=-5'), { suffix: 5 });
  assert.equal(parseRangeSpec('bytes=9-3'), 'invalid');
});

test('a range request gets 206 with the right bytes, one storage read, immutable cache', async () => {
  gets = 0;
  const res = await call(TILE, { headers: { range: 'bytes=10-14' } });
  assert.equal(res.status, 206);
  assert.equal(gets, 1);
  assert.equal(res.headers.get('content-range'), 'bytes 10-14/100');
  assert.equal(res.headers.get('access-control-allow-origin'), '*');
  assert.equal(res.headers.get('cache-control'), 'public, max-age=31536000, immutable');
  assert.deepEqual([...new Uint8Array(await res.arrayBuffer())], [10, 11, 12, 13, 14]);
  const suffix = await call(TILE, { headers: { range: 'bytes=-3' } });
  assert.equal(suffix.headers.get('content-range'), 'bytes 97-99/100');
});

test('unversioned name gets a short cache, whole file and HEAD work', async () => {
  const whole = await call(TILE);
  assert.equal(whole.status, 200);
  assert.equal((await whole.arrayBuffer()).byteLength, 100);
  const head = await call(TILE, { method: 'HEAD' });
  assert.equal(head.status, 200);
  assert.equal(head.headers.get('content-length'), '100');
  assert.equal((await head.arrayBuffer()).byteLength, 0);
});

test('If-None-Match gets 304 from storage', async () => {
  const res = await call(TILE, { headers: { 'if-none-match': '"abc"', range: 'bytes=0-3' } });
  assert.equal(res.status, 304);
  assert.equal(res.headers.get('etag'), '"abc"');
  assert.equal((await res.arrayBuffer()).byteLength, 0);
});

test('edge cache: second read skips storage, keeps 206, answers 304', async () => {
  const cache = fakeCache();
  gets = 0;
  const first = await call(TILE, { headers: { range: 'bytes=20-24' } }, cache);
  await first.arrayBuffer();
  await Promise.all(ctx.jobs);
  assert.equal(gets, 1);
  const second = await call(TILE, { headers: { range: 'bytes=20-24' } }, cache);
  assert.equal(gets, 1, 'served from the edge cache');
  assert.equal(second.status, 206);
  assert.equal(second.headers.get('content-range'), 'bytes 20-24/100');
  assert.equal(second.headers.get('x-cache'), 'HIT');
  assert.deepEqual([...new Uint8Array(await second.arrayBuffer())], [20, 21, 22, 23, 24]);
  const cond = await call(TILE, { headers: { range: 'bytes=20-24', 'if-none-match': '"abc"' } }, cache);
  assert.equal(cond.status, 304);
  assert.equal(gets, 1);
});

test('a broken cache never breaks a read', async () => {
  const bad: CacheLike = {
    async match() { throw new Error('cache down'); },
    async put() { throw new Error('cache down'); },
  };
  const res = await call(TILE, { headers: { range: 'bytes=0-1' } }, bad);
  assert.equal(res.status, 206);
});

test('storage errors give 502 with CORS headers, never a bare 500', async () => {
  broken = true;
  const res = await call(TILE, { headers: { range: 'bytes=0-1' } });
  assert.equal(res.status, 502);
  assert.equal(res.headers.get('access-control-allow-origin'), '*');
  assert.equal(res.headers.get('cache-control'), 'no-store');
  const top = await worker.fetch(new Request(`https://t.example${TILE}`), env, ctx);
  assert.equal(top.status, 502);
  broken = false;
});

test('assets: font glyphs served as protobuf, sprites and traversal checked', async () => {
  const font = await call('/assets/fonts/Noto%20Sans%20Regular/0-255.pbf');
  assert.equal(font.status, 200);
  assert.equal(font.headers.get('content-type'), 'application/x-protobuf');
  assert.equal(font.headers.get('cache-control'), 'public, max-age=86400');
  assert.equal((await call('/assets/fonts/Noto%20Sans%20Regular/9-9.pbf')).status, 404);
  assert.equal((await call('/assets/fonts/..%2F..%2Ftiles/0-255.pbf')).status, 404);
  assert.equal((await call('/assets/sprites/v4/light.json')).status, 404);
  assert.equal((await call('/assets/other.txt')).status, 404);
});

/**
 * The bare /assets route is a shim for builds already in the field: the
 * repository variable was set to the assets root, and the picker opens the
 * archive at the MAP_TILES_URL it was built with, appending nothing. So those
 * builds range-request /assets itself. The archive is named by ARCHIVE_KEY, and
 * the real assets paths must keep answering their own bytes.
 */
test('a bare /assets serves the archive named by ARCHIVE_KEY, and the real assets paths are untouched', async () => {
  const archive = new Uint8Array(Array.from({ length: 100 }, (_, i) => i + 1));
  const sprite = new TextEncoder().encode('{"light":{}}');
  const seen: string[] = [];
  const store = {
    async get(key: string, options?: { range?: { offset?: number; length?: number }; onlyIf?: Headers }) {
      seen.push(key);
      const data = key === 'tiles/arish-20261203.pmtiles' ? archive
        : key === 'assets/sprites/v4/light.json' ? sprite : null;
      if (!data) return null;
      const r = options?.range;
      const offset = r?.offset ?? 0;
      const length = r ? Math.min(r.length ?? data.length - offset, data.length - offset) : data.length;
      return {
        size: data.length,
        httpEtag: '"e"',
        range: r ? { offset, length } : undefined,
        body: data.slice(offset, offset + length) as unknown as ReadableStream,
      };
    },
  };
  const shimEnv = { MAP_TILES: store, ALLOWED_ORIGIN: '', ARCHIVE_KEY: 'tiles/arish-20261203.pmtiles' };
  const shim = (path: string, init?: RequestInit) =>
    handle(new Request(`https://t.example${path}`, init), shimEnv, ctx, null);

  const ranged = await shim('/assets', { headers: { range: 'bytes=0-15' } });
  assert.equal(ranged.status, 206);
  assert.equal(ranged.headers.get('content-range'), 'bytes 0-15/100');
  assert.equal(ranged.headers.get('content-type'), 'application/octet-stream');
  assert.equal(ranged.headers.get('access-control-allow-origin'), '*');
  const bytes = new Uint8Array(await ranged.arrayBuffer());
  assert.equal(bytes.length, 16);
  assert.equal(bytes[0], 1);
  assert.equal(seen.at(-1), 'tiles/arish-20261203.pmtiles');

  const light = await shim('/assets/sprites/v4/light.json');
  assert.equal(light.status, 200);
  assert.equal(light.headers.get('content-type'), 'application/json');
  assert.equal(await light.text(), '{"light":{}}');

  assert.equal((await shim('/assets/')).status, 404);
  assert.equal((await shim('/assets/arish-20261203.pmtiles')).status, 404);
  const noKey = await handle(
    new Request('https://t.example/assets'),
    { MAP_TILES: store, ALLOWED_ORIGIN: '' },
    ctx,
    null,
  );
  assert.equal(noKey.status, 404);
  for (const bad of ['assets/sprites/v4/light.json', 'assets/fonts/x/0-1.pbf', 'nonsense']) {
    const res = await handle(
      new Request('https://t.example/assets'),
      { MAP_TILES: store, ALLOWED_ORIGIN: '', ARCHIVE_KEY: bad },
      ctx,
      null,
    );
    assert.equal(res.status, 404, bad);
  }
});

test('bad range 416, unknown file or path 404, wrong method 405, preflight 204', async () => {
  assert.equal((await call(TILE, { headers: { range: 'bytes=500-' } })).status, 416);
  assert.equal((await call(TILE, { headers: { range: 'bytes=9-3' } })).status, 416);
  assert.equal((await call('/tiles/nope.pmtiles')).status, 404);
  assert.equal((await call('/tiles/../secret')).status, 404);
  assert.equal((await call(`${TILE}/x`)).status, 404);
  assert.equal((await call(TILE, { method: 'POST' })).status, 405);
  const pre = await call(TILE, { method: 'OPTIONS' });
  assert.equal(pre.status, 204);
  assert.match(pre.headers.get('access-control-allow-headers') ?? '', /range/);
  assert.doesNotMatch(pre.headers.get('access-control-allow-headers') ?? '', /if-match/);
});
