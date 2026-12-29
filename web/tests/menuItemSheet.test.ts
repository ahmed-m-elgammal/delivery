import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parsePricePiasters } from '../src/features/menu-import/domain/importRows.ts';
import { draftFor, sheetEdit } from '../src/features/menu-board/domain/itemSheet.ts';
import type { MenuItem } from '../src/features/menu/domain/menu.ts';

const item = (): MenuItem => ({
  id: 'kebab',
  categoryId: 's-grill',
  nameAr: 'كباب',
  nameEn: 'Kebab',
  available: true,
  needsPreparation: true,
  pendingEdit: false,
  pendingCategoryId: null,
  imageKey: '',
  pendingPhotoKey: '',
  pendingPhotoRemoved: false,
  sortOrder: 1,
  variants: [
    { id: 'v-half', labelAr: '', labelEn: '', pricePiasters: 7000 },
    { id: 'v-full', labelAr: '', labelEn: '', pricePiasters: 14000 },
  ],
});

test('the sheet opens on what the item says now', () => {
  assert.deepEqual(draftFor(item()), {
    nameAr: 'كباب',
    nameEn: 'Kebab',
    needsPreparation: true,
    prices: { 'v-half': '70', 'v-full': '140' },
    // the item's own weight state (0373/0376): not weighed, so false and empty
    soldByWeight: false,
    pricePerKilo: '',
    amountsGrams: '',
  });
});

test('an untouched sheet has nothing to send', () => {
  assert.deepEqual(sheetEdit(item(), draftFor(item()), parsePricePiasters), {
    edit: null,
    problem: 'noChange',
  });
});

test('a rename alone carries the name and no price', () => {
  const draft = { ...draftFor(item()), nameEn: ' Grilled kebab ' };
  assert.deepEqual(sheetEdit(item(), draft, parsePricePiasters), {
    edit: {
      kind: 'details',
      itemId: 'kebab',
      name: { ar: 'كباب', en: ' Grilled kebab ' },
      needsPreparation: null,
      // a rename says nothing about weight (0376): null, not false
      soldByWeight: null,
      pricePerKg: null,
      weightGrams: null,
      variants: [],
    },
    problem: null,
  });
});

test('a name blanked in both languages is refused before the insert', () => {
  const draft = { ...draftFor(item()), nameAr: ' ', nameEn: '' };
  assert.deepEqual(sheetEdit(item(), draft, parsePricePiasters), { edit: null, problem: 'blankName' });
});

test('only the size whose price moved is in the proposal', () => {
  const draft = { ...draftFor(item()), prices: { 'v-half': '70', 'v-full': '150' } };
  const result = sheetEdit(item(), draft, parsePricePiasters);
  assert.deepEqual(result.edit?.kind === 'details' ? result.edit.variants : null, [
    { id: 'v-full', price: 15000 },
  ]);
});

test('a price that is not a price stops the whole proposal', () => {
  const draft = { ...draftFor(item()), prices: { 'v-half': '7o', 'v-full': '150' } };
  assert.deepEqual(sheetEdit(item(), draft, parsePricePiasters), { edit: null, problem: 'badPrice' });
});

test('the preparation switch rides the same proposal as the name', () => {
  const draft = { ...draftFor(item()), nameEn: 'Kebab plate', needsPreparation: false };
  assert.deepEqual(sheetEdit(item(), draft, parsePricePiasters), {
    edit: {
      kind: 'details',
      itemId: 'kebab',
      name: { ar: 'كباب', en: 'Kebab plate' },
      needsPreparation: false,
      soldByWeight: null,
      pricePerKg: null,
      weightGrams: null,
      variants: [],
    },
    problem: null,
  });
});

test('a rename and a reprice are one proposal, because one item has one pending slot', () => {
  const draft = { ...draftFor(item()), nameEn: 'Kebab plate', prices: { 'v-half': '75', 'v-full': '140' } };
  const result = sheetEdit(item(), draft, parsePricePiasters);
  assert.equal(result.problem, null);
  assert.equal(result.edit?.kind, 'details');
  assert.deepEqual(result.edit?.kind === 'details' ? result.edit.variants : null, [
    { id: 'v-half', price: 7500 },
  ]);
});
