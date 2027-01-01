// The picture column: a sheet may only name a photo this shop already stores.
//
// On 1 Jan 2027 a 3,919-row pharmacy sheet carried its pictures as file paths
// ("images/94475.webp"). The import wrote them into photo_ref, approve_item_edit
// refuses any photo_ref that is not a stored menu photo key (22023, 0373), and
// 3,918 rows were queued that could never be approved - discovered only after
// thousands of one-by-one refusals. These tests pin both halves of the fix: the
// sheet refuses such a row before anything is queued, and the write refuses a
// key that is not this shop's before it inserts.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { parseDelimited } from '../src/features/menu-import/domain/csv.ts';
import { previewImport, type ImportProduct } from '../src/features/menu-import/domain/importRows.ts';
import { isPhotoKeyForShop, isStoredMenuPhotoKey, photoKeyShop } from '../src/features/menu-import/domain/photoRef.ts';
import { ImportWriteError, createSupabaseMenuImportRepository } from '../src/features/menu-import/data/menu-import-repository.ts';
import { setActingStoreId } from '../src/features/session/data/acting-store.ts';

const SHOP = '8f0c1f5c-0e33-4f0b-9a57-1f0d1d5e6a01';
const OTHER_SHOP = 'c1d2e3f4-a5b6-4c7d-8e9f-0a1b2c3d4e5f';
const PHOTO = '2b6a5b9e-3f2b-4a41-9d33-8c1f0a7b5d22';
const KEY = `menus/${SHOP}/${PHOTO}.webp`;
const OTHER_KEY = `menus/${OTHER_SHOP}/${PHOTO}.webp`;

const header = 'name_ar,name_en,category,price,in_stock,photo\n';

test('a sheet that names files in the picture column is refused row by row, before anything is queued', () => {
  const preview = previewImport(
    parseDelimited(`${header}شامبو,Shampoo,Care,45,yes,images/94475.webp\nصابون,Soap,Care,20,yes,images/94476.webp\n`),
  );
  assert.deepEqual(
    preview.rows.map((row) => row.errors),
    [['photoNotStored'], ['photoNotStored']],
  );
  assert.equal(preview.validCount, 0);
  assert.equal(preview.products.length, 0, 'a refused row must not become a proposal');
  assert.equal(preview.photoProblemCount, 2, 'the screen needs one number for the whole sheet');
});

test('a mixed sheet imports the rows it can and names the one it cannot', () => {
  // the real pharmacy case: a sheet where some rows carry a picture and some do
  // not. The good rows must still go in, and the refused one must be visible by
  // its line number - not silently dropped, and not dragged in with a bad field.
  const preview = previewImport(
    parseDelimited(
      `${header}شامبو,Shampoo,Care,45,yes,images/94475.webp\nصابون,Soap,Care,20,yes,${KEY}\nفوط,Towels,Home,60,yes,\n`,
    ),
  );
  assert.equal(preview.errorCount, 1);
  assert.equal(preview.validCount, 2);
  assert.equal(preview.photoProblemCount, 1);
  assert.deepEqual(
    preview.rows.filter((row) => row.errors.length > 0).map((row) => [row.line, row.errors]),
    [[2, ['photoNotStored']]],
  );
  assert.deepEqual(
    preview.products.map((product) => [product.nameEn, product.photoRef]),
    [
      ['Soap', KEY],
      ['Towels', null],
    ],
  );
});

test('a photo key this shop stores is kept, and travels into the proposal', () => {
  const preview = previewImport(parseDelimited(`${header}شامبو,Shampoo,Care,45,yes,${KEY}\n`));
  assert.equal(preview.errorCount, 0);
  assert.equal(preview.photoProblemCount, 0);
  assert.equal(preview.rows[0]?.item?.photoRef, KEY);
  assert.equal(preview.products[0]?.photoRef, KEY);
});

test('an empty picture cell is still fine: most sheets have no pictures at all', () => {
  const preview = previewImport(parseDelimited(`${header}شامبو,Shampoo,Care,45,yes,\n`));
  assert.equal(preview.errorCount, 0);
  assert.equal(preview.rows[0]?.item?.photoRef, null);
  assert.equal(preview.photoProblemCount, 0);
});

test('only the exact stored shape passes: the server refuses the rest, so the sheet does too', () => {
  assert.equal(isStoredMenuPhotoKey(KEY), true);
  // a path with no uuid segments, another extension, a bare file name, a key
  // with the picture's uuid where the shop's belongs
  for (const value of [
    'images/94475.webp',
    'shawarma.jpg',
    `menus/${SHOP}/${PHOTO}.gif`,
    `menus/not-a-uuid/${PHOTO}.webp`,
    `menus/${SHOP}/${PHOTO}.webp/`,
  ]) {
    assert.equal(isStoredMenuPhotoKey(value), false, value);
  }
});

test('a key belongs to one shop, and the shop segment is the one the server reads', () => {
  assert.equal(photoKeyShop(KEY), SHOP);
  assert.equal(photoKeyShop('images/94475.webp'), null);
  assert.equal(isPhotoKeyForShop(KEY, SHOP), true);
  assert.equal(isPhotoKeyForShop(KEY, OTHER_SHOP), false);
});

type Call = { table: string; op: string; arg?: unknown };

function fakeClient(vendorId: string, calls: Call[]): SupabaseClient {
  const reply = (table: string) => {
    const chain: Record<string, unknown> = {};
    const result = () => {
      if (table === 'vendor_staff') return { data: [{ vendor_id: vendorId }], error: null };
      return { data: [], error: null };
    };
    for (const m of ['select', 'eq', 'is', 'limit', 'order']) {
      chain[m] = (...args: unknown[]) => {
        calls.push({ table, op: m, arg: args.length > 1 ? args : args[0] });
        return chain;
      };
    }
    // the repository pages every read; this shop is empty, so one page ends it
    chain.range = (from: number, to: number) => {
      calls.push({ table, op: 'range', arg: [from, to] });
      return chain;
    };
    chain.then = (resolve: (value: unknown) => void) => resolve(result());
    chain.insert = (rows: unknown) => {
      calls.push({ table, op: 'insert', arg: rows });
      return Promise.resolve({ error: null });
    };
    return chain;
  };
  return {
    auth: { async getSession() { return { data: { session: { user: { id: 'u1' } } } }; } },
    from: (table: string) => reply(table),
  } as unknown as SupabaseClient;
}

function product(photoRef: string | null): ImportProduct {
  return {
    nameAr: 'شامبو',
    nameEn: 'Shampoo',
    category: 'Care',
    photoRef,
    variants: [{ line: 2, size: '', pricePiasters: 4500, available: true }],
  };
}

test('the write refuses a picture from another shop before it inserts anything', async () => {
  const calls: Call[] = [];
  setActingStoreId(null);
  const repo = createSupabaseMenuImportRepository(fakeClient(SHOP, calls));
  await assert.rejects(
    () => repo.submit([product(OTHER_KEY)]),
    (error: unknown) => error instanceof ImportWriteError && error.code === 'photoNotOurs',
  );
  assert.equal(calls.filter((call) => call.op === 'insert').length, 0, 'a refused import must write nothing');
});

test('the write sends a picture in the shop\'s own folder', async () => {
  const calls: Call[] = [];
  setActingStoreId(null);
  const repo = createSupabaseMenuImportRepository(fakeClient(SHOP, calls));
  assert.deepEqual(await repo.submit([product(KEY)]), { sent: 1, alreadyThere: 0 });
  const rows = calls.find((call) => call.op === 'insert')?.arg as Array<{ proposed: { photo_ref: string } }>;
  assert.equal(rows[0]?.proposed.photo_ref, KEY);
});

test('a sheet with no picture at all still writes photo_ref as null', async () => {
  const calls: Call[] = [];
  setActingStoreId(null);
  const repo = createSupabaseMenuImportRepository(fakeClient(SHOP, calls));
  assert.deepEqual(await repo.submit([product(null)]), { sent: 1, alreadyThere: 0 });
  const rows = calls.find((call) => call.op === 'insert')?.arg as Array<{ proposed: { photo_ref: null } }>;
  assert.equal(rows[0]?.proposed.photo_ref, null);
});
