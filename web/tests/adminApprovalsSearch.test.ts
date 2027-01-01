// Wave 1, the menu approvals search, at the level that needs no browser: what a
// query is allowed to find. The screen's own states (the count while a search is
// on, the no-match card) are covered in ui.test.ts, which needs jsdom.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { PendingEdit } from '../src/features/menu-approvals/domain/approvals.ts';

const { matchesApprovalQuery } = await import('../src/features/menu-approvals/domain/approvals.ts');

const edit = (over: Partial<PendingEdit> = {}): PendingEdit => ({
  id: 'e1',
  kind: 'new',
  catalog: null,
  changes: [],
  renameTo: null,
  moveToCategory: null,
  archive: false,
  preparation: null,
  vendorId: 'v1',
  vendorName: { ar: 'بيتزا كورنر', en: 'Pizza Corner' },
  name: { ar: 'مارجريتا', en: 'Margherita pizza' },
  category: { ar: 'أساسي', en: 'Mains' },
  variants: [],
  photoKey: null,
  optionGroups: null,
  submittedAt: '2026-12-07T08:00:00+02:00',
  ...over,
});

test('an empty or blank query keeps every row', () => {
  assert.equal(matchesApprovalQuery(edit(), ''), true);
  assert.equal(matchesApprovalQuery(edit(), '   '), true);
});

test('the item name, the store and the category all match, in either language', () => {
  assert.equal(matchesApprovalQuery(edit(), 'margherita'), true);
  assert.equal(matchesApprovalQuery(edit(), 'مارجريتا'), true);
  assert.equal(matchesApprovalQuery(edit(), 'pizza corner'), true);
  assert.equal(matchesApprovalQuery(edit(), 'بيتزا كورنر'), true);
  assert.equal(matchesApprovalQuery(edit(), 'mains'), true);
  assert.equal(matchesApprovalQuery(edit(), 'أساسي'), true);
  assert.equal(matchesApprovalQuery(edit(), 'koshari'), false);
});

test('a rename or a category move is found by the name it proposes', () => {
  const rename = edit({ kind: 'change', renameTo: { ar: 'بيتزا كبيرة', en: 'Family pizza' } });
  assert.equal(matchesApprovalQuery(rename, 'family'), true);
  const move = edit({ kind: 'change', moveToCategory: { ar: 'عروض', en: 'Offers' } });
  assert.equal(matchesApprovalQuery(move, 'offers'), true);
});

test('a size name finds the row that proposes it', () => {
  // Most vendor edits are a size price change; the size name is the only word a
  // reader has for it.
  const sized = edit({
    kind: 'change',
    variants: [{ label: { ar: 'كبير', en: 'Large' }, pricePiasters: 4_500, available: true }],
  });
  assert.equal(matchesApprovalQuery(sized, 'large'), true, 'the English size name is not searched');
  assert.equal(matchesApprovalQuery(sized, 'كبير'), true, 'the Arabic size name is not searched');
});
