import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parsePricePiasters } from '../src/features/menu-import/domain/importRows.ts';
import {
  checkPrice,
  pendingChanges,
  priceInputText,
} from '../src/features/menu-quick-edit/domain/quickEdit.ts';
import type { MenuItem } from '../src/features/menu/domain/menu.ts';

const item = (id: string, pricePiasters: number, available = true): MenuItem => ({
  id,
  categoryId: 'c',
  nameAr: id,
  nameEn: id,
  pricePiasters,
  available,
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

test('pending changes count each changed item once', () => {
  const saved = [item('a', 1000), item('b', 2000), item('c', 3000, false), item('d', 400)];
  const edited = [item('a', 1200), item('b', 2000, false), item('c', 3000, true), item('d', 500, false)];
  const changes = pendingChanges(saved, edited);
  assert.deepEqual(changes.priceIds, ['a', 'd']);
  assert.deepEqual(changes.stockIds, ['b', 'c', 'd']);
  assert.equal(changes.total, 4);
  assert.equal(pendingChanges(saved, saved).total, 0);
});

test('changing a price back to the saved one is no change', () => {
  const saved = [item('a', 1000)];
  assert.equal(pendingChanges(saved, [item('a', 1500)]).total, 1);
  assert.equal(pendingChanges(saved, [item('a', 1000)]).total, 0);
});
