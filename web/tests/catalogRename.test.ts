// A catalog rename in the approvals queue, and the one thing that must never
// happen to it: being read as an item. The two shapes come from two tables, so
// these tests pin the difference where the screens can see it.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import {
  matchesApprovalQuery,
  parseEdit,
} from '../src/features/menu-approvals/domain/approvals.ts';
import {
  parseCatalogEdit,
  type CatalogEditRow,
} from '../src/features/menu-approvals/domain/catalogEdits.ts';
import { MenuError, createSupabaseMenuRepository } from '../src/features/menu/data/menu-repository.ts';
import { approvalKind, changeKeys } from '../src/features/menu-approvals/presentation/approval-rows.ts';

const row: CatalogEditRow = {
  id: 'ce-1',
  category_id: 'cat-grills',
  submitted_at: '2026-12-24T19:00:00+02:00',
  categories: { name: { ar: 'مشاوي', en: 'Grills' } },
  vendors: { name: { ar: 'أبو طارق', en: 'Abu Tarek' } },
  proposed: { name: { ar: 'مشاوي على الفحم', en: 'Charcoal grills' } },
};

test('a queued catalog rename says it is about a catalog, with the name it replaces', () => {
  const edit = parseCatalogEdit(row);
  assert.equal(edit.kind, 'catalog');
  assert.deepEqual(edit.catalog, {
    categoryId: 'cat-grills',
    from: { ar: 'مشاوي', en: 'Grills' },
    to: { ar: 'مشاوي على الفحم', en: 'Charcoal grills' },
  });
  assert.equal(edit.name.en, 'Charcoal grills');
  assert.equal(edit.category.en, 'Grills');
  assert.equal(edit.vendorName.en, 'Abu Tarek');
});

test('a catalog rename carries no item: no variants, no prices, no sizes', () => {
  const edit = parseCatalogEdit(row);
  assert.deepEqual(edit.variants, []);
  assert.deepEqual(edit.changes, []);
  assert.equal(edit.renameTo, null);
  assert.equal(edit.moveToCategory, null);
  assert.equal(edit.archive, false);
  assert.equal(edit.preparation, null);
  assert.equal(edit.optionGroups, null);
  assert.equal(edit.photoKey, null);
});

test('an item proposal is still an item proposal, and says so', () => {
  const edit = parseEdit({
    id: 'ie-1',
    item_id: 'item-1',
    submitted_at: '2026-12-24T19:05:00+02:00',
    items: { name: { en: 'Kebab' }, item_variants: [{ id: 'v1', label: {}, price: 14000 }] },
    vendors: { name: { en: 'Abu Tarek' } },
    proposed: { name: { en: 'Grilled kebab' } },
  });
  assert.equal(edit.kind, 'change');
  assert.equal(edit.catalog, null);
  assert.equal(edit.renameTo?.en, 'Grilled kebab');
});

test('the queue words a catalog rename as one, not as a price or a name change on an item', () => {
  const edit = parseCatalogEdit(row);
  assert.deepEqual(changeKeys(edit), ['approvals.row.categoryRename']);
  assert.equal(approvalKind(edit), 'change', 'it changes something live, so it filters with the changes');
});

test('a catalog rename is found by either of its names and by its shop', () => {
  const edit = parseCatalogEdit(row);
  assert.equal(matchesApprovalQuery(edit, 'charcoal'), true);
  assert.equal(matchesApprovalQuery(edit, 'مشاوي'), true);
  assert.equal(matchesApprovalQuery(edit, 'abu tarek'), true);
  assert.equal(matchesApprovalQuery(edit, 'pizza'), false);
});

test('a rename whose proposed name is missing reads as blank, never as a throw', () => {
  const edit = parseCatalogEdit({ ...row, proposed: null });
  assert.deepEqual(edit.catalog?.to, {});
  assert.deepEqual(edit.name, {});
});

// The door's refusals all arrive as P0001 with the reason in the message (0320),
// so the form can only word them if the repository reads the message. A refusal
// that maps to nothing tells a vendor who does not own the catalog that the
// rename "did not send", which is a lie they can do nothing about.
const refusing = (message: string) =>
  ({
    rpc: async () => ({ data: null, error: { code: 'P0001', message } }),
  }) as unknown as SupabaseClient;

const renameFails = async (message: string) => {
  try {
    await createSupabaseMenuRepository(refusing(message)).submitCategoryRename('cat-grills', { ar: '', en: 'X' });
  } catch (caught) {
    assert.ok(caught instanceof MenuError);
    return caught.code;
  }
  return 'it sent';
};

test('a vendor renaming another shop\'s catalog is told it is not allowed', async () => {
  assert.equal(await renameFails('category_rename:not_allowed'), 'notAllowed');
});

test('a name another catalog already carries is told apart from a failed send', async () => {
  assert.equal(await renameFails('category_rename:name_taken'), 'nameTaken');
});

test('a refusal this door does not know is still a failure, not a wrong reason', async () => {
  assert.equal(await renameFails('category_rename:something_new'), 'failed');
});
