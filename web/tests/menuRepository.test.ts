import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { MenuError, createSupabaseMenuRepository } from '../src/features/menu/data/menu-repository.ts';
import { cursorAfter, lowestPrice, parseMenuRow, localName } from '../src/features/menu/domain/menu.ts';

const row = {
  id: 'i1',
  category_id: null,
  name: { en: 'Kebab' },
  is_available: false,
  needs_preparation: false,
  sort_order: 4,
  has_pending_edit: true,
  variants: [
    { id: 'v2', label: { en: 'Full' }, price: 14000 },
    { id: 'v1', label: { en: 'Half' }, price: 7000 },
  ],
};

test('a menu row parses: sizes, lowest price, empty Arabic name falls back', () => {
  const item = parseMenuRow(row);
  assert.equal(item.nameAr, '');
  assert.equal(localName(item.nameAr, item.nameEn, 'ar'), 'Kebab');
  assert.equal(lowestPrice(item), 7000);
  assert.deepEqual(cursorAfter([item]), { sort: 4, id: 'i1' });
  assert.equal(cursorAfter([]), null);
});

test('the page read sends the cursor and returns the total', async () => {
  let args: Record<string, unknown> = {};
  const client = {
    rpc: async (_name: string, params: Record<string, unknown>) => {
      args = params;
      return { data: [{ ...row, total: '9' }], error: null };
    },
  } as unknown as SupabaseClient;
  const repo = createSupabaseMenuRepository(client);
  const result = await repo.page({ vendorId: 'v', categoryId: null, query: '  ', cursor: { sort: 2, id: 'x' } });
  assert.equal(result.total, 9);
  assert.equal(result.items.length, 1);
  assert.equal(args.p_query, null);
  assert.equal(args.p_after_sort, 2);
  assert.equal(args.p_after_id, 'x');
});

test('a refused stock switch and a second pending edit map to typed errors', async () => {
  const failing = (code: string) =>
    ({
      rpc: async () => ({ data: null, error: { code } }),
      auth: { getSession: async () => ({ data: { session: { user: { id: 'u' } } } }) },
      from: () => ({ insert: async () => ({ error: { code } }) }),
    }) as unknown as SupabaseClient;
  await assert.rejects(
    createSupabaseMenuRepository(failing('42501')).setAvailability('i', false),
    (error: MenuError) => error.code === 'notAllowed',
  );
  await assert.rejects(
    createSupabaseMenuRepository(failing('23505')).submitPriceEdits('v', [{ itemId: 'i', variants: [{ id: 'a', price: 1 }] }]),
    (error: MenuError) => error.code === 'alreadyPending',
  );
});
