// The gateway against fakes: Supabase over a stubbed fetch, R2 and the menu
// worker as in-memory objects. Run with `npm test`.
import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import worker from '../src/index.ts';
import type { Env } from '../src/http.ts';

const VENDOR = '11111111-1111-4111-8111-111111111111';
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

test('anyone can read a library product photo at /library, and nothing else', async () => {
  const product = '22222222-2222-4222-8222-222222222222';
  const photo = '33333333-3333-4333-8333-333333333333';
  stored.set(`library/${product}/${photo}.webp`, {
    bytes: new Uint8Array([82, 73, 70, 70]).buffer,
    type: 'image/webp',
  });
  const read = await worker.fetch(new Request(`https://w.test/library/${product}/${photo}.webp`), env());
  assert.equal(read.status, 200);
  assert.equal(read.headers.get('content-type'), 'image/webp');
  // the picture is ours, and every vendor adds the same product with it, so no
  // token is asked for and every vendor's phone draws the same bytes
  assert.deepEqual(new Uint8Array(await read.arrayBuffer()), new Uint8Array([82, 73, 70, 70]));
  // a key the import could not have written is not served
  assert.equal((await worker.fetch(new Request(`https://w.test/library/${product}/${photo}.png`), env())).status, 404);
  assert.equal(
    (await worker.fetch(new Request(`https://w.test/library/${product}/not-a-key.webp`), env())).status,
    404,
  );
  // the manifest the import keeps beside the photos is not a picture
  assert.equal((await worker.fetch(new Request('https://w.test/library/manifest.json'), env())).status, 404);
});

test('a shop item added from the library serves its picture on the menu route', async () => {
  // a shop item added from the library stores the library's key (0331), and both
  // apps build an item's address on the menu route with the stored key after it:
  // /menu/library/<product>/<uuid>.webp, and the tile asks for the same with
  // .thumb before the extension. Both used to 404, so every shop that added from
  // the library showed a broken tile.
  const product = '55555555-5555-4555-8555-555555555555';
  const photo = '66666666-6666-4666-8666-666666666666';
  stored.set(`library/${product}/${photo}.webp`, {
    bytes: new Uint8Array([82, 73, 70, 70]).buffer,
    type: 'image/webp',
  });
  const full = await worker.fetch(new Request(`https://w.test/menu/library/${product}/${photo}.webp`), env());
  assert.equal(full.status, 200);
  assert.equal(full.headers.get('content-type'), 'image/webp');
  assert.deepEqual(new Uint8Array(await full.arrayBuffer()), new Uint8Array([82, 73, 70, 70]));
  // the tile: a library picture has no thumbnail, so the thumbnail address
  // answers with the picture rather than a broken image
  const thumb = await worker.fetch(new Request(`https://w.test/menu/library/${product}/${photo}.thumb.jpg`), env());
  assert.equal(thumb.status, 200);
  assert.deepEqual(new Uint8Array(await thumb.arrayBuffer()), new Uint8Array([82, 73, 70, 70]));
  // and nothing wider got opened: a library key that is not one is still a 404
  assert.equal((await worker.fetch(new Request('https://w.test/menu/library/not-a-product/x.webp'), env())).status, 404);
});

test('the menu route serves only the two shapes it owns, and nothing that merely looks like them', async () => {
  // The reviewer of #827 put twenty paths at this route and every one was
  // refused; this test is that list, so the fence stays the width it was measured
  // at instead of proving only that a fence exists. A library key is the shape
  // this route learned to answer, which is exactly why it is worth trying to widen
  // it by hand: traversal, extra segments, case, null bytes, and a brand key
  // dressed up as a menu path.
  const product = '77777777-7777-4777-8777-777777777777';
  const photo = '88888888-8888-4888-8888-888888888888';
  const menuPhoto = '99999999-9999-4999-8999-999999999999';
  stored.set(`library/${product}/${photo}.webp`, { bytes: new Uint8Array([82, 73, 70, 70]).buffer, type: 'image/webp' });
  stored.set(`menus/${VENDOR}/${menuPhoto}.webp`, { bytes: new Uint8Array([1, 2, 3]).buffer, type: 'image/webp' });

  const refused = [
    `/menu/library/..%2f..%2fsecrets.webp`,
    `/menu/library/${product}/${photo}.webp/extra`,
    `/menu//library/${product}/${photo}.webp`,
    `/menu/library//${product}/${photo}.webp`,
    `/menu/library/${product}//${photo}.webp`,
    `/menu/library/${product}/${photo}.PNG`,
    `/menu/Library/${product}/${photo}.webp`,
    `/menu/library/${product}/${photo}.webp%00.jpg`,
    `/menu/library/${product}/not-a-key.webp`,
    `/menu/library/${product}/${photo}.gif`,
    `/menu/library/manifest.json`,
    `/menu/brands/${VENDOR}/${menuPhoto}.webp`,
    `/menu/library/${product}/${photo}.thumb.png`,
    `/menu/library/${product}/${photo}`,
    `/menu/library/${product}`,
    `/menu/library`,
    `/menu/${product}/${photo}.webp`,
  ];
  for (const path of refused) {
    const response = await worker.fetch(new Request(`https://w.test${path}`), env());
    assert.equal(response.status, 404, `${path} should be refused`);
    assert.equal(response.headers.get('cache-control'), 'no-store', `${path} should not be cached`);
  }

  // A `..` segment never reaches the worker in either spelling: the URL parser
  // resolves plain and %2e-encoded dot segments before the request exists, so
  // /menu/library/../library/x arrives here as /menu/library/x and serves the
  // picture it names. That is the parser doing its job, not a hole in the fence -
  // what the fence answers is the key that comes out, and a traversal that leaves
  // the library (/menu/library/..%2f..%2fsecrets.webp above) is still refused.
  // A trailing slash is normalised by the route itself (every path is stripped of
  // its trailing slashes), so it names the same object rather than a second one.
  for (const traversal of [
    `https://w.test/menu/library/../library/${product}/${photo}.webp`,
    `https://w.test/menu/library/%2e%2e/library/${product}/${photo}.webp`,
    `https://w.test/menu/library/${product}/${photo}.webp/`,
  ]) {
    assert.equal((await worker.fetch(new Request(traversal), env())).status, 200);
  }

  // and the two shapes the route does own still serve, so the fence is narrow and
  // not shut
  assert.equal((await worker.fetch(new Request(`https://w.test/menu/library/${product}/${photo}.webp`), env())).status, 200);
  assert.equal((await worker.fetch(new Request(`https://w.test/menu/${VENDOR}/${menuPhoto}.webp`), env())).status, 200);
});

test('a malformed escape is a 404, not a 500, and a HEAD answers like a GET', async () => {
  // decodeURIComponent throws on %zz, and a throw inside the handler was a 500
  // for a request that simply named nothing. A bad escape is the same answer as
  // any other address this route does not know.
  for (const path of ['/menu/%zz', '/library/%zz', '/brand/%zz']) {
    const response = await worker.fetch(new Request(`https://w.test${path}`), env());
    assert.equal(response.status, 404, `${path} should be a 404`);
  }
  // and a HEAD asks the same question as a GET: the picture is there, and the
  // answer carries no body
  const product = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
  const photo = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
  stored.set(`library/${product}/${photo}.webp`, { bytes: new Uint8Array([82, 73, 70, 70]).buffer, type: 'image/webp' });
  const head = await worker.fetch(new Request(`https://w.test/menu/library/${product}/${photo}.webp`, { method: 'HEAD' }), env());
  assert.equal(head.status, 200);
  assert.equal(head.headers.get('content-type'), 'image/webp');
  assert.equal(await head.text(), '');
  const missing = await worker.fetch(new Request('https://w.test/menu/library/not-a-product/x.webp', { method: 'HEAD' }), env());
  assert.equal(missing.status, 404);
});

test('a bad escape is a 404 on every route that decodes a path, not only the public ones', async () => {
  // #829 guarded the three public reads. The same unguarded decode was still on
  // the signed-in routes, where a malformed escape was a 500 for someone who was
  // already allowed in: still the same one-line fix, and it will not be fresher
  // later.
  for (const [path, method] of [
    ['/photos/%zz', 'GET'],
    ['/photos/%zz', 'DELETE'],
    ['/branding/%zz', 'GET'],
    ['/branding/%zz', 'DELETE'],
  ] as const) {
    const response = await worker.fetch(new Request(`https://w.test${path}`, { method }), env());
    assert.equal(response.status, 404, `${method} ${path} should be a 404`);
  }
});
