import assert from 'node:assert/strict';
import test from 'node:test';
import { matchesApprovalQuery, type PendingEdit } from '../src/features/menu-approvals/domain/approvals.ts';

function edit(over: Partial<PendingEdit> = {}): PendingEdit {
  return {
    id: 'e1',
    kind: 'new',
  catalog: null,
    changes: [],
    renameTo: null,
    moveToCategory: null,
    archive: false,
    preparation: null,
    vendorId: 'v1',
    vendorName: { en: 'Abu Tarek', ar: 'أبو طارق' },
    name: { en: 'Koshary', ar: 'كشري' },
    category: { en: 'Mains', ar: 'أطباق' },
    variants: [{ label: { en: 'Large', ar: 'كبير' }, pricePiasters: 4500, available: true }],
    photoKey: null,
    optionGroups: null,
    submittedAt: '2026-12-01T10:00:00Z',
    ...over,
  };
}

test('an empty search keeps the whole queue', () => {
  assert.equal(matchesApprovalQuery(edit(), ''), true);
  assert.equal(matchesApprovalQuery(edit(), '   '), true);
});

test('the item, the store and the category match in either language', () => {
  assert.equal(matchesApprovalQuery(edit(), 'kosh'), true);
  assert.equal(matchesApprovalQuery(edit(), 'كشري'), true);
  assert.equal(matchesApprovalQuery(edit(), 'abu tarek'), true);
  assert.equal(matchesApprovalQuery(edit(), 'أبو'), true);
  assert.equal(matchesApprovalQuery(edit(), 'mains'), true);
});

test('a size name finds the line, which is how a menu is read on the phone', () => {
  assert.equal(matchesApprovalQuery(edit(), 'large'), true);
  assert.equal(matchesApprovalQuery(edit(), 'كبير'), true);
});

test('a price finds the line, in pounds not piasters', () => {
  assert.equal(matchesApprovalQuery(edit(), '45'), true);
  assert.equal(matchesApprovalQuery(edit(), '4500'), false);
});

test('a rename target and a move-to category are searched too', () => {
  const moved = edit({ renameTo: { en: 'Koshary special', ar: '' }, moveToCategory: { en: 'Specials', ar: '' } });
  assert.equal(matchesApprovalQuery(moved, 'special'), true);
});

test('nothing matching returns false, and an empty edit does not throw', () => {
  assert.equal(matchesApprovalQuery(edit(), 'pizza'), false);
  const bare = edit({ vendorName: {}, name: {}, category: {}, variants: [] });
  assert.equal(matchesApprovalQuery(bare, 'anything'), false);
  assert.equal(matchesApprovalQuery(bare, ''), true);
});
