// Removing a section (0336): a catalog proposal in the queue, and a door that
// refuses a section still holding items with the count the vendor has to act on.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import {
  parseCatalogEdit,
  type CatalogEditRow,
} from '../src/features/menu-approvals/domain/catalogEdits.ts';
import {
  SectionRemovalError,
  createSupabaseMenuRepository,
} from '../src/features/menu/data/menu-repository.ts';
import { approvalKind, changeKeys } from '../src/features/menu-approvals/presentation/approval-rows.ts';

const removalRow: CatalogEditRow = {
  id: 'ce-2',
  category_id: 'cat-oils',
  submitted_at: '2026-12-25T10:00:00+02:00',
  categories: { name: { ar: 'زيوت', en: 'Oils' } },
  vendors: { name: { ar: 'طيبة', en: 'Tayba' } },
  proposed: { remove: true, category_id: 'cat-oils', name: { ar: 'زيوت', en: 'Oils' } },
};

test('a queued removal is its own kind, named after the section it would delete', () => {
  const edit = parseCatalogEdit(removalRow);
  assert.equal(edit.kind, 'removal');
  assert.deepEqual(edit.name, { ar: 'زيوت', en: 'Oils' });
  assert.deepEqual(edit.category, {}, 'the section name is the row, not a second line under it');
  assert.deepEqual(edit.catalog, { categoryId: 'cat-oils', from: { ar: 'زيوت', en: 'Oils' }, to: {} });
  assert.equal(edit.vendorName.en, 'Tayba');
});

test('a removal carries no item and no rename: it is not a rename with a blank name', () => {
  const edit = parseCatalogEdit(removalRow);
  assert.deepEqual(edit.variants, []);
  assert.deepEqual(edit.changes, []);
  assert.equal(edit.renameTo, null);
  assert.equal(edit.moveToCategory, null);
  assert.equal(edit.archive, false);
  assert.equal(edit.optionGroups, null);
});

test('the queue words a removal as a removal', () => {
  const edit = parseCatalogEdit(removalRow);
  assert.deepEqual(changeKeys(edit), ['approvals.row.categoryRemove']);
  assert.equal(approvalKind(edit), 'change', 'it changes something live, so it filters with the changes');
});

test('a removal whose section is already gone still reads, from the id inside the proposal', () => {
  const edit = parseCatalogEdit({ ...removalRow, category_id: null as unknown as string, categories: null });
  assert.equal(edit.kind, 'removal');
  assert.equal(edit.catalog?.categoryId, 'cat-oils');
  assert.deepEqual(edit.name, { ar: 'زيوت', en: 'Oils' });
});

const refusing = (error: { code?: string; message?: string }) =>
  ({ rpc: async () => ({ data: null, error }) }) as unknown as SupabaseClient;

const removalFails = async (error: { code?: string; message?: string }) => {
  try {
    await createSupabaseMenuRepository(refusing(error)).requestSectionRemoval('cat-oils');
  } catch (caught) {
    assert.ok(caught instanceof SectionRemovalError);
    return caught;
  }
  throw new Error('it sent');
};

test('a section with items is refused with the count, so the screen can say how many', async () => {
  const failure = await removalFails({ code: 'P0001', message: 'section_removal:has_items:3' });
  assert.equal(failure.code, 'hasItems');
  assert.equal(failure.itemCount, 3);
});

test('another shop\'s section, a second request and a section already gone each read as themselves', async () => {
  assert.equal((await removalFails({ code: '42501', message: 'section_removal:not_allowed' })).code, 'notAllowed');
  assert.equal(
    (await removalFails({ code: 'P0001', message: 'section_removal:already_pending' })).code,
    'alreadyPending',
  );
  assert.equal((await removalFails({ code: 'P0002', message: 'section_removal:not_found' })).code, 'gone');
});

test('a refusal this door does not know is still a failure, not a wrong reason', async () => {
  assert.equal((await removalFails({ code: 'P0001', message: 'section_removal:something_new' })).code, 'failed');
});

test('the request goes to its own function, and nothing else', async () => {
  const calls: string[] = [];
  const client = {
    rpc: async (name: string) => {
      calls.push(name);
      return { data: 'edit-1', error: null };
    },
  } as unknown as SupabaseClient;
  await createSupabaseMenuRepository(client).requestSectionRemoval('cat-oils');
  assert.deepEqual(calls, ['request_section_removal']);
});
