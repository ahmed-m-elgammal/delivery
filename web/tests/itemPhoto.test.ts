// An item's own picture: the proposal that carries it, the address a customer's
// phone reads, what a picker may hand over, the gateway calls, and what the
// admin's queue says about a picture change (0194, workers/menu-photos).
import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  MAX_PICKED_PHOTO_BYTES,
  itemPhotoThumbUrl,
  itemPhotoUrl,
  photoProblem,
} from '../src/features/menu/domain/item-photo.ts';
import { parseMenuRow } from '../src/features/menu/domain/menu.ts';
import {
  ItemPhotoGatewayError,
  createItemPhotoGateway,
} from '../src/features/menu/data/item-photo-gateway.ts';
import { parseEdit } from '../src/features/menu-approvals/domain/approvals.ts';
import type { SupabaseClient } from '@supabase/supabase-js';
import { MenuError, createSupabaseMenuRepository } from '../src/features/menu/data/menu-repository.ts';

const VENDOR = 'fb910000-0000-4000-8000-00000000000a';
const KEY = `menus/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.jpg`;

test('the picture is written through set_item_photo, at once, and answered back', async () => {
  const calls: Array<{ rpc: string; args: Record<string, unknown> }> = [];
  const client = {
    rpc: async (rpc: string, args: Record<string, unknown>) => {
      calls.push({ rpc, args });
      return { data: KEY, error: null };
    },
  } as unknown as SupabaseClient;
  const stored = await createSupabaseMenuRepository(client).setItemPhoto('i1', KEY);
  assert.equal(stored, KEY);
  assert.deepEqual(calls, [{ rpc: 'set_item_photo', args: { p_item_id: 'i1', p_key: KEY } }]);
  // null is how the picture is taken away
  await createSupabaseMenuRepository(client).setItemPhoto('i1', null);
  assert.deepEqual(calls[1], { rpc: 'set_item_photo', args: { p_item_id: 'i1', p_key: null } });
});

test('each refusal 0194 can raise reaches the screen as its own code', async () => {
  const failure = (message: string) =>
    createSupabaseMenuRepository({
      rpc: async () => ({ data: null, error: { message } }),
    } as unknown as SupabaseClient).setItemPhoto('i1', KEY);
  await assert.rejects(failure('vendor_item_photo:not_signed_in'), (error: MenuError) => error.code === 'noSession');
  await assert.rejects(failure('vendor_item_photo:not_your_item'), (error: MenuError) => error.code === 'notAllowed');
  await assert.rejects(failure('vendor_item_photo:item_not_found'), (error: MenuError) => error.code === 'gone');
  await assert.rejects(failure('vendor_item_photo:invalid_key'), (error: MenuError) => error.code === 'invalid');
  await assert.rejects(failure('something else'), (error: MenuError) => error.code === 'failed');
});

test('the menu read gives the item its picture and the one a waiting proposal would give it', () => {
  const base = {
    id: 'i1',
    category_id: null,
    name: { ar: 'كباب', en: 'Kebab' },
    is_available: true,
    needs_preparation: true,
    sort_order: 1,
    has_pending_edit: false,
    variants: [],
  };
  const live = parseMenuRow({ ...base, image_key: KEY, pending_photo_key: null, pending_photo_removed: false });
  assert.equal(live.imageKey, KEY);
  assert.equal(live.pendingPhotoKey, '');
  assert.equal(live.pendingPhotoRemoved, false);

  const waiting = parseMenuRow({ ...base, has_pending_edit: true, image_key: '', pending_photo_key: KEY });
  assert.equal(waiting.imageKey, '');
  assert.equal(waiting.pendingPhotoKey, KEY);

  const removal = parseMenuRow({ ...base, has_pending_edit: true, image_key: KEY, pending_photo_removed: true });
  assert.equal(removal.imageKey, KEY, 'the live picture stays until the removal is approved');
  assert.equal(removal.pendingPhotoRemoved, true);

  // a row that predates 0194 says nothing about a picture and reads as none
  const older = parseMenuRow(base);
  assert.equal(older.imageKey, '');
  assert.equal(older.pendingPhotoKey, '');
  assert.equal(older.pendingPhotoRemoved, false);
});

test('a stored key becomes the public address the app reads, and nothing else does', () => {
  assert.equal(itemPhotoUrl(KEY, 'https://photos.test'), `https://photos.test/menu/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.jpg`);
  // a trailing slash on the build value is not a doubled slash in the address
  assert.equal(itemPhotoUrl(KEY, 'https://photos.test/'), `https://photos.test/menu/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.jpg`);
  // a key saved without the prefix still resolves, the way the app's builder allows
  assert.equal(itemPhotoUrl(`${VENDOR}/x.jpg`, 'https://photos.test'), `https://photos.test/menu/${VENDOR}/x.jpg`);
  assert.equal(itemPhotoUrl('', 'https://photos.test'), null);
  assert.equal(itemPhotoUrl(KEY, ''), null);
});

test('a file that is not a picture, or is far too big, is refused before it is read', () => {
  assert.equal(photoProblem({ type: 'image/jpeg', size: 400_000 }), null);
  assert.equal(photoProblem({ type: 'image/webp', size: 400_000 }), null);
  assert.equal(photoProblem({ type: 'application/pdf', size: 400_000 }), 'badType');
  assert.equal(photoProblem({ type: 'image/gif', size: 400_000 }), 'badType');
  assert.equal(photoProblem({ type: 'image/jpeg', size: 0 }), 'badType');
  assert.equal(photoProblem({ type: 'image/jpeg', size: MAX_PICKED_PHOTO_BYTES + 1 }), 'tooLarge');
});

test('the upload goes to the item route with the vendor own sign-in and answers the key', async () => {
  const seen: Array<{ url: string; method: string; auth: string | null; type: string | null }> = [];
  const gateway = createItemPhotoGateway('https://photos.test/', async () => 'token', (async (input, init) => {
    seen.push({
      url: String(input),
      method: init?.method ?? 'GET',
      auth: new Headers(init?.headers).get('authorization'),
      type: new Headers(init?.headers).get('content-type'),
    });
    return Response.json({ kind: 'item', key: KEY, used_uploads: 1, ceiling_uploads: 60 });
  }) as typeof fetch);
  const key = await gateway.upload(new Blob([new Uint8Array([1])], { type: 'image/jpeg' }));
  assert.equal(key, KEY);
  assert.deepEqual(seen, [
    { url: 'https://photos.test/photos/item', method: 'POST', auth: 'Bearer token', type: 'image/jpeg' },
  ]);
});

test('the upload names the store the dashboard is acting for, and names none when there is none', async () => {
  const headers: Array<string | null> = [];
  const capture = (async (_input: RequestInfo | URL, init?: RequestInit) => {
    headers.push(new Headers(init?.headers).get('x-vendor-id'));
    return Response.json({ kind: 'item', key: KEY, used_uploads: 1, ceiling_uploads: 60 });
  }) as typeof fetch;
  await createItemPhotoGateway('https://photos.test', async () => 'token', capture, () => VENDOR).upload(new Blob(['x'], { type: 'image/jpeg' }));
  // a single-store login sends no header at all, exactly as before
  await createItemPhotoGateway('https://photos.test', async () => 'token', capture, () => null).upload(new Blob(['x'], { type: 'image/jpeg' }));
  assert.deepEqual(headers, [VENDOR, null]);
});

test('a spent day, a wrong type and a stranger each reach the screen as their own code', async () => {
  const failure = (status: number, body: unknown) =>
    createItemPhotoGateway('https://photos.test', async () => 'token', (async () =>
      Response.json(body, { status })) as typeof fetch);
  await assert.rejects(failure(429, { error: 'item_photo_quota' }).upload(new Blob(['x'])), (error: ItemPhotoGatewayError) => error.code === 'quota');
  await assert.rejects(failure(415, { error: 'unsupported_image_type' }).upload(new Blob(['x'])), (error: ItemPhotoGatewayError) => error.code === 'badType');
  await assert.rejects(failure(401, { error: 'unauthorized' }).upload(new Blob(['x'])), (error: ItemPhotoGatewayError) => error.code === 'noSession');
  // a login that covers two stores and named none, and one naming a store that
  // is not theirs: two answers the screen must tell apart, so it can ask
  await assert.rejects(failure(400, { error: 'vendor_required' }).upload(new Blob(['x'])), (error: ItemPhotoGatewayError) => error.code === 'chooseStore');
  await assert.rejects(failure(403, { error: 'not_your_vendor' }).upload(new Blob(['x'])), (error: ItemPhotoGatewayError) => error.code === 'notYourStore');
  // an answer with no key is not a stored picture, whatever the status said
  await assert.rejects(failure(200, { kind: 'item' }).upload(new Blob(['x'])), (error: ItemPhotoGatewayError) => error.code === 'failed');
});

test('the key is confirmed on the owner route before it is queued on an item', async () => {
  const urls: string[] = [];
  const gateway = createItemPhotoGateway('https://photos.test', async () => 'token', (async (input: RequestInfo | URL) => {
    urls.push(String(input));
    return new Response(null, { status: 200 });
  }) as typeof fetch);
  assert.equal(await gateway.confirm(KEY), true);
  assert.deepEqual(urls, [`https://photos.test/photos/${KEY}`]);
});

test('the admin queue reads a picture change as one, and not the page an import came from', () => {
  const change = parseEdit({
    id: 'e1',
    item_id: 'i1',
    submitted_at: 'x',
    proposed: { photo_ref: KEY },
    items: { name: { en: 'Kebab' } },
  });
  assert.equal(change.photoKey, KEY);

  const removal = parseEdit({
    id: 'e2',
    item_id: 'i2',
    submitted_at: 'x',
    proposed: { photo_ref: null },
    items: { name: { en: 'Kofta' } },
  });
  assert.equal(removal.photoKey, null, 'a removal names no picture to show');

  // a new item from the import carries the page photo: that is where it was read
  // from, not a picture the vendor set on the item
  const imported = parseEdit({ id: 'e3', item_id: null, submitted_at: 'x', proposed: { name: { en: 'Rice' }, photo_ref: KEY } });
  assert.equal(imported.photoKey, KEY);
});

test('the thumbnail address is the picture address with .thumb before the extension', () => {
  assert.equal(
    itemPhotoThumbUrl(KEY, 'https://photos.test'),
    `https://photos.test/menu/${VENDOR}/6f1d6c2e-0000-4000-8000-000000000001.thumb.jpg`,
  );
  // a picture stored as png still gets a jpeg thumbnail, because the dashboard
  // draws it through a canvas
  assert.equal(
    itemPhotoThumbUrl(`menus/${VENDOR}/abc.png`, 'https://photos.test/'),
    `https://photos.test/menu/${VENDOR}/abc.thumb.jpg`,
  );
  assert.equal(itemPhotoThumbUrl('', 'https://photos.test'), null);
});

test('one upload carries the picture and its thumbnail, and answers the picture key', async () => {
  const seen: Array<{ url: string; contentType: string | null; photo: File | null; thumb: File | null }> = [];
  const gateway = createItemPhotoGateway('https://photos.test', async () => 'token', (async (input, init) => {
    const form = init?.body instanceof FormData ? init.body : null;
    seen.push({
      url: String(input),
      contentType: new Headers(init?.headers).get('content-type'),
      photo: (form?.get('photo') as File | null) ?? null,
      thumb: (form?.get('thumb') as File | null) ?? null,
    });
    return Response.json({ kind: 'item', key: KEY, thumb_key: KEY.replace(/\.jpg$/, '.thumb.jpg'), used_uploads: 1, ceiling_uploads: 60 });
  }) as typeof fetch);
  const key = await gateway.upload(
    new Blob([new Uint8Array([1, 2, 3])], { type: 'image/jpeg' }),
    new Blob([new Uint8Array([4])], { type: 'image/jpeg' }),
  );
  assert.equal(key, KEY);
  assert.equal(seen.length, 1, 'the upload was not made');
  assert.equal(seen[0].url, 'https://photos.test/photos/item');
  // the browser writes the multipart boundary itself
  assert.equal(seen[0].contentType, null);
  assert.equal(seen[0].photo?.size, 3);
  assert.equal(seen[0].thumb?.size, 1);
});
