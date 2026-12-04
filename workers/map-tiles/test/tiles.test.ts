import assert from 'node:assert/strict';
import { test } from 'node:test';
import worker from '../src/index.ts';
import { parseRange } from '../src/range.ts';

const FILE = new Uint8Array(Array.from({ length: 100 }, (_, i) => i));

const bucket = {
  async head(key: string) {
    return key === 'arish.pmtiles' ? { size: FILE.length, httpEtag: '"abc"' } : null;
  },
  async get(key: string, options?: { range?: { offset: number; length: number } }) {
    if (key !== 'arish.pmtiles') return null;
    const slice = options?.range ? FILE.slice(options.range.offset, options.range.offset + options.range.length) : FILE;
    return { size: FILE.length, httpEtag: '"abc"', body: new Response(slice).body };
  },
};
const env = { MAP_TILES: bucket, ALLOWED_ORIGIN: '' };
const call = (path: string, init?: RequestInit) => worker.fetch(new Request(`https://t.example${path}`, init), env);

test('range parsing', () => {
  assert.equal(parseRange(null, 100), null);
  assert.deepEqual(parseRange('bytes=0-9', 100), { offset: 0, length: 10 });
  assert.deepEqual(parseRange('bytes=90-', 100), { offset: 90, length: 10 });
  assert.deepEqual(parseRange('bytes=-5', 100), { offset: 95, length: 5 });
  assert.deepEqual(parseRange('bytes=90-500', 100), { offset: 90, length: 10 });
  for (const bad of ['bytes=100-', 'bytes=9-3', 'bytes=0-1,5-6', 'items=0-1', 'bytes=-', 'bytes=-0']) {
    assert.equal(parseRange(bad, 100), 'invalid', bad);
  }
});

test('a range request gets 206 with the right bytes and headers', async () => {
  const res = await call('/tiles/arish.pmtiles', { headers: { range: 'bytes=10-14' } });
  assert.equal(res.status, 206);
  assert.equal(res.headers.get('content-range'), 'bytes 10-14/100');
  assert.equal(res.headers.get('access-control-allow-origin'), '*');
  assert.equal(res.headers.get('etag'), '"abc"');
  assert.deepEqual([...new Uint8Array(await res.arrayBuffer())], [10, 11, 12, 13, 14]);
});

test('no range sends the whole file, HEAD sends no body', async () => {
  const whole = await call('/tiles/arish.pmtiles');
  assert.equal(whole.status, 200);
  assert.equal((await whole.arrayBuffer()).byteLength, 100);
  const head = await call('/tiles/arish.pmtiles', { method: 'HEAD' });
  assert.equal(head.status, 200);
  assert.equal(head.headers.get('content-length'), '100');
  assert.equal((await head.arrayBuffer()).byteLength, 0);
});

test('bad range 416, unknown file or path 404, wrong method 405, preflight 204', async () => {
  assert.equal((await call('/tiles/arish.pmtiles', { headers: { range: 'bytes=500-' } })).status, 416);
  assert.equal((await call('/tiles/nope.pmtiles')).status, 404);
  assert.equal((await call('/tiles/../secret')).status, 404);
  assert.equal((await call('/tiles/arish.pmtiles/x')).status, 404);
  assert.equal((await call('/tiles/arish.pmtiles', { method: 'POST' })).status, 405);
  const pre = await call('/tiles/arish.pmtiles', { method: 'OPTIONS' });
  assert.equal(pre.status, 204);
  assert.match(pre.headers.get('access-control-allow-headers') ?? '', /range/);
});
