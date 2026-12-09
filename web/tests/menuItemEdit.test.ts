import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { MenuError, createSupabaseMenuRepository } from '../src/features/menu/data/menu-repository.ts';
import { detailsReady, itemEditProposal } from '../src/features/menu/domain/menu.ts';
import { parseEdit, proposedCategoryIds } from '../src/features/menu-approvals/domain/approvals.ts';

test('a rename proposal trims names and leaves a blank language out', () => {
  assert.deepEqual(
    itemEditProposal({ kind: 'details', itemId: 'i', name: { ar: '  ', en: ' Grilled kebab ' }, needsPreparation: null, variants: [] }),
    { name: { en: 'Grilled kebab' } },
  );
  assert.deepEqual(
    itemEditProposal({ kind: 'details', itemId: 'i', name: { ar: 'كباب', en: '' }, needsPreparation: null, variants: [] }),
    { name: { ar: 'كباب' } },
  );
});

test('a details proposal carries only the parts the vendor moved', () => {
  assert.deepEqual(
    itemEditProposal({ kind: 'details', itemId: 'i', name: null, needsPreparation: null, variants: [{ id: 'v1', price: 1200 }] }),
    { variants: [{ id: 'v1', price: 1200 }] },
  );
  assert.deepEqual(
    itemEditProposal({ kind: 'details', itemId: 'i', name: null, needsPreparation: true, variants: [] }),
    { needs_preparation: true },
  );
});

test('a move carries the section alone: no name, so no rename is claimed', () => {
  assert.deepEqual(itemEditProposal({ kind: 'move', itemId: 'i', categoryId: 'c1' }), { category_id: 'c1' });
});

test('the preparation switch rides the same proposal, and only when the vendor moved it', () => {
  assert.deepEqual(
    itemEditProposal({ kind: 'details', itemId: 'i', name: { ar: 'مياه', en: 'Water' }, needsPreparation: false, variants: [] }),
    { name: { ar: 'مياه', en: 'Water' }, needs_preparation: false },
  );
  assert.deepEqual(
    itemEditProposal({ kind: 'details', itemId: 'i', name: { ar: 'مياه', en: 'Water' }, needsPreparation: null, variants: [] }),
    { name: { ar: 'مياه', en: 'Water' } },
  );
});

test('removal is an archive proposal that stands alone, never a delete', () => {
  assert.deepEqual(itemEditProposal({ kind: 'archive', itemId: 'i' }), { archive: true });
});

test('a name needs at least one language', () => {
  assert.equal(detailsReady(' ', ''), false);
  assert.equal(detailsReady('', 'Kebab'), true);
});

test('the item edit is one pending item_edits row, and nothing is ever deleted', async () => {
  let inserted: Record<string, unknown> | null = null;
  let deleted = false;
  const client = {
    auth: { getSession: async () => ({ data: { session: { user: { id: 'u1' } } } }) },
    from: (table: string) => ({
      insert: async (row: Record<string, unknown>) => {
        assert.equal(table, 'item_edits');
        inserted = row;
        return { error: null };
      },
      delete: () => {
        deleted = true;
      },
    }),
  } as unknown as SupabaseClient;
  await createSupabaseMenuRepository(client).submitItemEdit('v1', { kind: 'archive', itemId: 'i1' });
  assert.deepEqual(inserted, {
    vendor_id: 'v1',
    item_id: 'i1',
    proposed: { archive: true },
    status: 'pending',
    submitted_by: 'u1',
  });
  assert.equal(deleted, false);
});

test('a second pending edit on the item maps to alreadyPending', async () => {
  const client = {
    auth: { getSession: async () => ({ data: { session: { user: { id: 'u' } } } }) },
    from: () => ({ insert: async () => ({ error: { code: '23505' } }) }),
  } as unknown as SupabaseClient;
  await assert.rejects(
    createSupabaseMenuRepository(client).submitItemEdit('v', { kind: 'archive', itemId: 'i' }),
    (error: MenuError) => error.code === 'alreadyPending',
  );
});

test('the admin sees the new name, the category it moves to, and an archive', () => {
  const rows = [
    { id: 'e1', item_id: 'i1', submitted_at: 'x', proposed: { name: { en: 'New' }, category_id: 'c1' }, items: { name: { en: 'Old' } } },
    { id: 'e2', item_id: 'i2', submitted_at: 'x', proposed: { archive: true }, items: { name: { en: 'Gone' } } },
  ];
  assert.deepEqual(proposedCategoryIds(rows), ['c1']);
  const [rename, archive] = rows.map((row) => parseEdit(row, new Map([['c1', { en: 'Sides' }]])));
  assert.equal(rename?.renameTo?.en, 'New');
  assert.equal(rename?.moveToCategory?.en, 'Sides');
  assert.equal(rename?.name.en, 'Old');
  assert.equal(rename?.archive, false);
  assert.equal(archive?.archive, true);
  assert.equal(archive?.renameTo, null);
  assert.equal(rename?.preparation, null);
});

test('the admin sees the preparation switch a proposal turns off', () => {
  const [row] = [
    { id: 'e3', item_id: 'i3', submitted_at: 'x', proposed: { needs_preparation: false }, items: { name: { en: 'Water' } } },
  ].map((entry) => parseEdit(entry));
  assert.equal(row?.preparation, false);
});
