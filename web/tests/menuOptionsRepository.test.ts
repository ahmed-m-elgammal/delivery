// The choices door and the choices read: the columns the customer app reads,
// the vendor's order kept, and 0171's refusals told apart.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { MenuError, createSupabaseMenuRepository } from '../src/features/menu/data/menu-repository.ts';

const row = (sortOrder: number, en: string, optionOrder: number[] = [1]) => ({
  sort_order: sortOrder,
  option_groups: {
    name: { ar: 'إضافات', en },
    kind: 'extra',
    min_select: 0,
    max_select: null,
    options: optionOrder.map((order) => ({
      name: { en: `option ${order}` },
      price: order * 100,
      is_available: true,
      sort_order: order,
    })),
  },
});

test('the choices read embeds the groups the customer app embeds, in the vendor order', async () => {
  let columns = '';
  const client = {
    from: () => ({
      select: (asked: string) => {
        columns = asked;
        return {
          eq: () => ({
            maybeSingle: async () => ({
              data: { item_option_groups: [row(2, 'Bread'), row(1, 'Add-ons', [2, 1])] },
              error: null,
            }),
          }),
        };
      },
    }),
  } as unknown as SupabaseClient;
  const groups = await createSupabaseMenuRepository(client).itemOptions('i1');
  assert.match(columns, /item_option_groups\(/);
  assert.match(columns, /option_groups\(/);
  assert.match(columns, /options\(/);
  assert.deepEqual(
    groups.map((group) => group.nameEn),
    ['Add-ons', 'Bread'],
  );
  assert.deepEqual(
    groups[0]?.options.map((option) => option.pricePiasters),
    [100, 200],
  );
});

test('an item with no groups reads as no groups, not as an error', async () => {
  const client = {
    from: () => ({
      select: () => ({ eq: () => ({ maybeSingle: async () => ({ data: { item_option_groups: null }, error: null }) }) }),
    }),
  } as unknown as SupabaseClient;
  assert.deepEqual(await createSupabaseMenuRepository(client).itemOptions('i1'), []);
});

test('saving choices goes through the vendor door, not an insert', async () => {
  const seen: { name?: string; params?: Record<string, unknown> } = {};
  const client = {
    rpc: async (name: string, params: Record<string, unknown>) => {
      seen.name = name;
      seen.params = params;
      return { data: 'edit-1', error: null };
    },
  } as unknown as SupabaseClient;
  const groups = [{ name: { ar: 'إضافات' }, kind: 'extra', min_select: 0, max_select: null, options: [] }];
  await createSupabaseMenuRepository(client).submitItemOptions('i1', groups, []);
  assert.equal(seen.name, 'submit_item_options_edit');
  assert.deepEqual(seen.params, { p_item_id: 'i1', p_groups: groups, p_expected: [] });
});

test('0171 refusals are told apart by what it says', async () => {
  const failing = (error: { code: string; message: string }) =>
    ({ rpc: async () => ({ data: null, error }) }) as unknown as SupabaseClient;
  await assert.rejects(
    createSupabaseMenuRepository(failing({ code: 'P0001', message: 'submit_item_options_edit:already_pending' }))
      .submitItemOptions('i', [], []),
    (error: MenuError) => error.code === 'alreadyPending',
  );
  await assert.rejects(
    createSupabaseMenuRepository(failing({ code: 'P0001', message: 'submit_item_options_edit:not_allowed' }))
      .submitItemOptions('i', [], []),
    (error: MenuError) => error.code === 'notAllowed',
  );
  await assert.rejects(
    createSupabaseMenuRepository(failing({ code: '42501', message: 'permission denied' })).submitItemOptions('i', [], []),
    (error: MenuError) => error.code === 'notAllowed',
  );
  await assert.rejects(
    createSupabaseMenuRepository(failing({ code: 'P0001', message: 'submit_item_options_edit:invalid_groups' }))
      .submitItemOptions('i', [], []),
    (error: MenuError) => error.code === 'invalid',
  );
  await assert.rejects(
    createSupabaseMenuRepository(failing({ code: 'P0001', message: 'submit_item_options_edit:item_not_found' }))
      .submitItemOptions('i', [], []),
    (error: MenuError) => error.code === 'gone',
  );
});
