// The branding screen reads and writes vendors.logo_key and vendors.cover_key
// and sends the pictures through the menu photo gateway (0189,
// workers/menu-photos). Holds down: the public address a customer's phone
// reads, the refusals a vendor can hit before and after the upload, the exact
// arguments of set_vendor_branding, and that a refusal keeps the server's code.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import {
  MAX_PICKED_BYTES,
  brandingFailureFor,
  brandingUrl,
  keyOf,
  pictureProblem,
  withKey,
} from '../src/features/branding/domain/branding.ts';
import { createBrandingGateway, BrandingGatewayError } from '../src/features/branding/data/branding-gateway.ts';
import { BrandingError, createSupabaseBrandingRepository } from '../src/features/branding/data/branding-repository.ts';

const VENDOR = 'fb910000-0000-4000-8000-00000000000a';
const KEY = `brands/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.jpg`;

test('a stored key becomes the public address the app reads, and nothing else does', () => {
  assert.equal(brandingUrl(KEY, 'https://photos.test'), `https://photos.test/brand/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.jpg`);
  // a trailing slash on the build value is not a doubled slash in the address
  assert.equal(brandingUrl(KEY, 'https://photos.test/'), `https://photos.test/brand/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.jpg`);
  // a key saved without the prefix still resolves, the way menuPhotoUrl allows
  assert.equal(brandingUrl(`fb910000-0000-4000-8000-00000000000a/x.jpg`, 'https://photos.test'), 'https://photos.test/brand/fb910000-0000-4000-8000-00000000000a/x.jpg');
  assert.equal(brandingUrl('', 'https://photos.test'), null);
  assert.equal(brandingUrl(KEY, ''), null);
});

test('a file that is not a picture, or is far too big, is refused before it is read', () => {
  assert.equal(pictureProblem({ type: 'image/jpeg', size: 400_000 }), null);
  assert.equal(pictureProblem({ type: 'image/webp', size: 400_000 }), null);
  assert.equal(pictureProblem({ type: 'application/pdf', size: 400_000 }), 'badType');
  assert.equal(pictureProblem({ type: 'image/gif', size: 400_000 }), 'badType');
  assert.equal(pictureProblem({ type: 'image/jpeg', size: 0 }), 'badType');
  assert.equal(pictureProblem({ type: 'image/jpeg', size: MAX_PICKED_BYTES + 1 }), 'tooLarge');
});

test('every refusal 0189 can raise reaches the screen as its own code', () => {
  assert.equal(brandingFailureFor('vendor_branding:not_signed_in'), 'notSignedIn');
  assert.equal(brandingFailureFor('vendor_branding:not_your_vendor'), 'notAllowed');
  assert.equal(brandingFailureFor('vendor_branding:invalid_key'), 'invalidKey');
  assert.equal(brandingFailureFor('vendor_branding:invalid_kind'), 'invalidKind');
  assert.equal(brandingFailureFor('something else entirely'), 'failed');
  assert.equal(brandingFailureFor(undefined), 'failed');
});

test('one slot changes and the other is left alone', () => {
  const branding = { logoKey: KEY, coverKey: 'brands/x/y.png' };
  assert.equal(keyOf(branding, 'logo'), KEY);
  assert.equal(keyOf(branding, 'cover'), 'brands/x/y.png');
  assert.deepEqual(withKey(branding, 'logo', ''), { logoKey: '', coverKey: 'brands/x/y.png' });
  assert.deepEqual(withKey(branding, 'cover', ''), { logoKey: KEY, coverKey: '' });
});

test('the gateway posts the picture to the branding route with the vendor token', async () => {
  const sent: Array<{ url: string; init: RequestInit }> = [];
  const gateway = createBrandingGateway('https://photos.test/', async () => 'token', (async (url, init) => {
    sent.push({ url: String(url), init: init as RequestInit });
    return Response.json({ kind: 'cover', key: KEY });
  }) as typeof fetch);

  const picture = new Blob([new Uint8Array([1, 2, 3])], { type: 'image/jpeg' });
  assert.equal(await gateway.upload('cover', picture), KEY);
  assert.equal(sent[0].url, 'https://photos.test/branding?kind=cover');
  assert.equal(sent[0].init.method, 'POST');
  assert.equal(new Headers(sent[0].init.headers).get('authorization'), 'Bearer token');
  assert.equal(new Headers(sent[0].init.headers).get('content-type'), 'image/jpeg');
});

test('a refused upload keeps the reason: an oversized picture, a spent session, a lost key', async () => {
  const answer = (status: number, body: unknown) =>
    createBrandingGateway('https://photos.test', async () => 'token', (async () => Response.json(body, { status })) as typeof fetch);
  const picture = new Blob([new Uint8Array([1])], { type: 'image/jpeg' });

  await assert.rejects(
    () => answer(413, { error: 'image_too_large' }).upload('logo', picture),
    (error: unknown) => error instanceof BrandingGatewayError && error.code === 'tooLarge',
  );
  await assert.rejects(
    () => answer(401, { error: 'unauthorized' }).upload('logo', picture),
    (error: unknown) => error instanceof BrandingGatewayError && error.code === 'noSession',
  );
  await assert.rejects(
    () => answer(200, { kind: 'logo' }).upload('logo', picture),
    (error: unknown) => error instanceof BrandingGatewayError && error.code === 'failed',
  );
  await assert.rejects(
    () => createBrandingGateway('https://photos.test', async () => null).upload('logo', picture),
    (error: unknown) => error instanceof BrandingGatewayError && error.code === 'noSession',
  );
});

interface Call {
  name: string;
  params: Record<string, unknown>;
}

function fakeClient(answer: { data?: unknown; error?: { message: string } | null }): {
  client: SupabaseClient;
  calls: Call[];
  selects: string[];
} {
  const calls: Call[] = [];
  const selects: string[] = [];
  const client = {
    async rpc(name: string, params: Record<string, unknown>) {
      calls.push({ name, params });
      return { data: answer.data ?? null, error: answer.error ?? null };
    },
    from() {
      return {
        select(columns: string) {
          selects.push(columns);
          return {
            eq() {
              return {
                async maybeSingle() {
                  return { data: answer.data ?? null, error: answer.error ?? null };
                },
              };
            },
          };
        },
      };
    },
  };
  return { client: client as unknown as SupabaseClient, calls, selects };
}

test('the vendor row is read for both keys, and an unset slot reads as empty', async () => {
  const { client, selects } = fakeClient({ data: { logo_key: KEY, cover_key: null } });
  const repository = createSupabaseBrandingRepository(client);

  const branding = await repository.load(VENDOR);

  assert.equal(selects[0], 'logo_key, cover_key');
  assert.deepEqual(branding, { logoKey: KEY, coverKey: '' });
});

test('a login with no vendor row is named, not silently empty', async () => {
  const { client } = fakeClient({ data: null });
  const repository = createSupabaseBrandingRepository(client);
  await assert.rejects(
    () => repository.load(VENDOR),
    (error: unknown) => error instanceof BrandingError && error.code === 'vendorNotFound',
  );
});

test('saving sends the vendor, the slot and the key to set_vendor_branding', async () => {
  const { client, calls } = fakeClient({ data: KEY });
  const repository = createSupabaseBrandingRepository(client);

  assert.equal(await repository.save(VENDOR, 'logo', KEY), KEY);
  assert.equal(calls[0].name, 'set_vendor_branding');
  assert.deepEqual(calls[0].params, { p_vendor_id: VENDOR, p_kind: 'logo', p_key: KEY });
});

test('removing a picture clears the slot with a null key', async () => {
  const { client, calls } = fakeClient({ data: null });
  const repository = createSupabaseBrandingRepository(client);

  assert.equal(await repository.save(VENDOR, 'cover', null), '');
  assert.deepEqual(calls[0].params, { p_vendor_id: VENDOR, p_kind: 'cover', p_key: null });
});

test('a refused save keeps the server code so the screen can name it', async () => {
  const { client } = fakeClient({ error: { message: 'vendor_branding:not_your_vendor' } });
  const repository = createSupabaseBrandingRepository(client);
  await assert.rejects(
    () => repository.save(VENDOR, 'logo', KEY),
    (error: unknown) => error instanceof BrandingError && error.code === 'notAllowed',
  );
});

test('a key is confirmed only when the worker still has the picture', async () => {
  const calls: Array<{ url: string; method: string; store: string | null }> = [];
  const answer = (status: number, store: string | null = VENDOR) =>
    createBrandingGateway(
      'https://photos.test',
      async () => 'token',
      (async (url, init) => {
        calls.push({
          url: String(url),
          method: (init?.method as string) ?? 'GET',
          store: new Headers(init?.headers).get('x-vendor-id'),
        });
        return new Response(null, { status });
      }) as typeof fetch,
      () => store,
    );

  assert.equal(await answer(200).confirm(KEY), true);
  assert.equal(calls[0].url, `https://photos.test/branding/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.jpg`);
  // the store the screen shows goes with the read, or a login that runs more
  // than one store is answered vendor_required and the picture looks lost
  assert.equal(calls[0].store, VENDOR);
  assert.equal(await answer(404).confirm(KEY), false);
  assert.equal(await answer(500).confirm(KEY), false);
  // a session with no store resolved yet sends no header at all, never an empty one
  await answer(200, null).confirm(KEY);
  assert.equal(calls.at(-1)?.store, null);
  await assert.rejects(
    () => createBrandingGateway('https://photos.test', async () => null).confirm(KEY),
    (error: unknown) => error instanceof BrandingGatewayError && error.code === 'noSession',
  );
});

test('a replaced picture is dropped at the owner route, and a failure there is swallowed', async () => {
  const calls: Array<{ url: string; method: string; store: string | null }> = [];
  const gateway = createBrandingGateway(
    'https://photos.test',
    async () => 'token',
    (async (url, init) => {
      calls.push({
        url: String(url),
        method: (init?.method as string) ?? 'GET',
        store: new Headers(init?.headers).get('x-vendor-id'),
      });
      throw new Error('network down');
    }) as typeof fetch,
    () => VENDOR,
  );

  await gateway.discard(KEY);
  assert.equal(calls[0].method, 'DELETE');
  assert.equal(calls[0].url, `https://photos.test/branding/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.jpg`);
  assert.equal(calls[0].store, VENDOR);
});
