import assert from 'node:assert/strict';
import { test } from 'node:test';
import { GatewayError, createPhotoGateway, type GatewayFailure } from '../src/features/menu-photo-import/data/photo-gateway.ts';
import { enPhoto } from '../src/i18n/en-photo.ts';
import { arPhoto } from '../src/i18n/ar-photo.ts';
import {
  piastersFrom,
  checked,
  problemsOf,
  productsFrom,
  rowsFromDraft,
} from '../src/features/menu-photo-import/domain/reviewDraft.ts';
import { buildProposal } from '../src/features/menu-import/domain/proposals.ts';

const DRAFT = {
  items: [
    { name: { ar: 'شاورما فراخ' }, category: { ar: 'سندوتشات' }, variants: [{ label: null, price: 7000 }], needs_review: false },
    {
      name: { ar: 'بيتزا', en: 'Pizza' },
      category: { ar: 'بيتزا' },
      variants: [
        { label: { ar: 'وسط' }, price: 10000 },
        { label: { ar: 'كبير' }, price: null },
      ],
      needs_review: true,
    },
  ],
  unreadable: [{ text: '...', reason: 'cut off' }],
};

test('a draft becomes rows in pounds; a price the model could not read stays empty and flagged', () => {
  const { rows, unreadable } = rowsFromDraft(DRAFT);
  assert.equal(unreadable, 1);
  assert.deepEqual(rows[1]?.sizes, [{ label: '', price: '70' }]);
  assert.deepEqual(rows[0]?.sizes, [{ label: 'وسط', price: '100' }, { label: 'كبير', price: '' }]);
  assert.equal(rows[0]?.doubt, true);
  assert.deepEqual(problemsOf(rows[1]!), []);
  assert.deepEqual(problemsOf(rows[0]!), ['priceInvalid']);
});

test('flagged rows come first and each group keeps its printed order', () => {
  const item = (ar: string, needs_review: boolean) => ({ name: { ar }, category: { ar: 'x' }, variants: [{ label: null, price: 1000 }], needs_review });
  const { rows } = rowsFromDraft({ items: [item('أ', false), item('ب', true), item('ج', false), item('د', true)] });
  assert.deepEqual(rows.map((row) => row.nameAr), ['ب', 'د', 'أ', 'ج']);
});

test('editing a flagged row clears its flag and leaves the rest alone', () => {
  const { rows } = rowsFromDraft(DRAFT);
  const flagged = rows[0]!;
  const after = checked({ ...flagged, nameAr: 'x' });
  assert.equal(after.doubt, false);
  assert.equal(after.nameAr, 'x');
  assert.equal(checked(rows[1]!), rows[1]);
});

test('junk in the draft gives no rows instead of an error', () => {
  assert.deepEqual(rowsFromDraft(null).rows, []);
  assert.deepEqual(rowsFromDraft({ items: ['x', 3, null] }).rows, []);
});

test('typed prices become whole piasters, and zero, text and three decimals are refused', () => {
  assert.equal(piastersFrom('45.5'), 4550);
  assert.equal(piastersFrom('١٠٠'), 10000);
  for (const bad of ['', '0', 'abc', '1.234', '-5']) assert.equal(piastersFrom(bad), null);
});

test('only rows with no problem are queued, and they carry the photo key', () => {
  const { rows } = rowsFromDraft(DRAFT);
  const fixed = rows.map((row) => ({ ...row, sizes: row.sizes.map((s) => ({ ...s, price: s.price || '140' })) }));
  assert.equal(productsFrom(rows, 'menus/v/p.jpg').length, 1);
  const products = productsFrom(fixed, 'menus/v/p.jpg');
  assert.equal(products.length, 2);
  const proposal = buildProposal(products[0]!);
  assert.deepEqual(proposal.variants.map((v) => v.price), [10000, 14000]);
  assert.equal(proposal.photo_ref, 'menus/v/p.jpg');
});

test('the gateway call sends the vendor token and the photo, and maps refusals to codes', async () => {
  const seen: Array<{ url: string; auth: string | null; type: string | null }> = [];
  let reply = () => Response.json({ photo_key: 'menus/v/p.jpg', draft: DRAFT });
  const send = (async (url: string, init: RequestInit) => {
    const headers = new Headers(init.headers);
    seen.push({ url, auth: headers.get('authorization'), type: headers.get('content-type') });
    return reply();
  }) as unknown as typeof fetch;
  const gateway = createPhotoGateway('https://g.test/', async () => 'tok', send);
  const photo = new Blob([new Uint8Array([1])], { type: 'image/jpeg' });
  assert.equal((await gateway.upload(photo)).photoKey, 'menus/v/p.jpg');
  assert.deepEqual(seen, [{ url: 'https://g.test/photos', auth: 'Bearer tok', type: 'image/jpeg' }]);

  for (const [error, status, code] of [
    ['many_vendors', 403, 'manyVendors'],
    ['no_vendor', 403, 'noVendor'],
    ['image_too_large', 413, 'tooLarge'],
    ['quota', 502, 'quota'],
    ['boom', 502, 'failed'],
  ] as const) {
    reply = () => Response.json({ error }, { status });
    await assert.rejects(gateway.upload(photo), (e: unknown) => e instanceof GatewayError && e.code === code);
  }
  const signedOut = createPhotoGateway('https://g.test', async () => null, send);
  await assert.rejects(signedOut.upload(photo), (e: unknown) => e instanceof GatewayError && e.code === 'noSession');
});

// Every code the gateway can hand the screen. Typed as a full record so adding
// a member to GatewayFailure does not compile until it is named here, and every
// name here is then checked against both languages below.
const SCREEN_CODES: Record<GatewayFailure, true> = {
  notConnected: true,
  noSession: true,
  noVendor: true,
  manyVendors: true,
  tooLarge: true,
  badType: true,
  unreadable: true,
  quota: true,
  failed: true,
};

test('a spent allowance reaches the vendor as its own sentence, in both languages', async () => {
  // What the gateway returns when the menu worker says the day's neurons are gone.
  const send = (async () =>
    Response.json(
      { error: 'quota', message: "The menu reader can't take photos right now. Add the items manually, or try this photo again later." },
      { status: 502 },
    )) as unknown as typeof fetch;
  const gateway = createPhotoGateway('https://g.test', async () => 'tok', send);
  const code = await gateway.upload(new Blob([new Uint8Array([1])], { type: 'image/jpeg' })).then(
    () => 'no error',
    (e: unknown) => (e instanceof GatewayError ? e.code : 'other'),
  );

  // PhotoImportView renders `photo.error.${state.error}`, so these two are the
  // exact sentences a vendor reads. Asserting on the worker's message instead is
  // what let this go wrong: the sentence existed and never reached the screen.
  assert.equal(code, 'quota');
  assert.equal(
    enPhoto[`photo.error.${code}`],
    "The menu reader can't take photos right now. Add the items manually, or try this photo again later.",
  );
  assert.equal(
    arPhoto[`photo.error.${code}`],
    'قارئ المنيو مش قادر يستقبل صور دلوقتي. ضيف الأصناف بنفسك، أو جرّب الصورة تاني بعدين.',
  );
  assert.notEqual(enPhoto[`photo.error.${code}`], enPhoto['photo.error.failed']);
  assert.notEqual(arPhoto[`photo.error.${code}`], arPhoto['photo.error.failed']);
});

test('every code the gateway can hand the screen has a sentence in both languages', () => {
  for (const code of Object.keys(SCREEN_CODES)) {
    assert.equal(typeof enPhoto[`photo.error.${code}`], 'string', `missing en sentence for ${code}`);
    assert.equal(typeof arPhoto[`photo.error.${code}`], 'string', `missing ar sentence for ${code}`);
  }
});

test('an admin or owner downloads the stored photo with the token; a failure is a code', async () => {
  const seen: Array<{ url: string; auth: string | null }> = [];
  let ok = true;
  const send = (async (url: string, init: RequestInit) => {
    seen.push({ url, auth: new Headers(init.headers).get('authorization') });
    return ok ? new Response(new Uint8Array([1, 2])) : new Response('no', { status: 403 });
  }) as unknown as typeof fetch;
  const gateway = createPhotoGateway('https://g.test/', async () => 'tok', send);
  assert.equal((await gateway.download('menus/v/p.jpg')).size, 2);
  assert.deepEqual(seen, [{ url: 'https://g.test/photos/menus/v/p.jpg', auth: 'Bearer tok' }]);
  ok = false;
  await assert.rejects(gateway.download('menus/v/p.jpg'), (e: unknown) => e instanceof GatewayError && e.code === 'failed');
});
