import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parsePricePiasters } from '../src/features/menu-import/domain/importRows.ts';
import {
  NO_EDITS,
  checkPrice,
  pendingChanges,
  priceEdits,
  priceInputText,
  withEdits,
} from '../src/features/menu-quick-edit/domain/quickEdit.ts';
import type { MenuItem } from '../src/features/menu/domain/menu.ts';

const item = (id: string, prices: number[], available = true, pendingEdit = false): MenuItem => ({
  id,
  categoryId: 'c',
  nameAr: id,
  nameEn: id,
  available,
  needsPreparation: true,
  pendingEdit,
  sortOrder: 1,
  variants: prices.map((pricePiasters, index) => ({
    id: `${id}-v${index}`,
    labelAr: '',
    labelEn: '',
    pricePiasters,
  })),
});

test('typed price: pounds in, piasters out, same typing rules as the import', () => {
  assert.deepEqual(checkPrice('45', parsePricePiasters), { ok: true, piasters: 4500 });
  assert.deepEqual(checkPrice('٤٥٫٥', parsePricePiasters), { ok: true, piasters: 4550 });
  assert.deepEqual(checkPrice('45,5', parsePricePiasters), { ok: true, piasters: 4550 });
});

test('typed price: empty, text, zero and negative are rejected', () => {
  for (const text of ['', 'abc', '0', '-5', '4.555']) {
    assert.deepEqual(checkPrice(text, parsePricePiasters), { ok: false }, text);
  }
});

test('price input text drops needless zeros and round-trips', () => {
  assert.equal(priceInputText(4500), '45');
  assert.equal(priceInputText(4550), '45.5');
  assert.equal(priceInputText(4505), '45.05');
  assert.equal(priceInputText(99), '0.99');
  for (const piasters of [100, 4505, 12000, 125050]) {
    assert.equal(parsePricePiasters(priceInputText(piasters)), piasters);
  }
});

test('pending changes count each changed item once, sizes included', () => {
  const saved = [item('a', [1000]), item('b', [2000]), item('c', [3000], false), item('d', [400, 800])];
  const overlay = {
    prices: { 'a-v0': 1200, 'd-v1': 900, 'b-v0': 2000 },
    stock: { b: false, c: true, d: false },
  };
  const changes = pendingChanges(saved, overlay);
  assert.deepEqual(changes.priceIds, ['a', 'd']);
  assert.deepEqual(changes.stockIds, ['b', 'c', 'd']);
  assert.equal(changes.total, 4);
  assert.equal(pendingChanges(saved, NO_EDITS).total, 0);
});

test('a price or switch set back to the saved value is no change', () => {
  const saved = [item('a', [1000])];
  assert.equal(pendingChanges(saved, { prices: { 'a-v0': 1500 }, stock: {} }).total, 1);
  assert.equal(pendingChanges(saved, { prices: { 'a-v0': 1000 }, stock: { a: true } }).total, 0);
});

test('edits are laid over the saved row without changing it', () => {
  const saved = item('a', [1000, 2000]);
  const shown = withEdits(saved, { prices: { 'a-v1': 2500 }, stock: { a: false } });
  assert.deepEqual(shown.variants.map((v) => v.pricePiasters), [1000, 2500]);
  assert.equal(shown.available, false);
  assert.equal(saved.variants[1].pricePiasters, 2000);
});

test('approval rows carry only changed sizes, one per item, and skip items already waiting', () => {
  const saved = [item('a', [1000, 2000]), item('b', [500]), item('c', [700], true, true)];
  const overlay = { prices: { 'a-v1': 2500, 'c-v0': 800 }, stock: {} };
  assert.deepEqual(priceEdits(saved, overlay), [{ itemId: 'a', variants: [{ id: 'a-v1', price: 2500 }] }]);
});
