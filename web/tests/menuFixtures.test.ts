import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { parseDelimited } from '../src/features/menu-import/domain/csv.ts';
import { previewImport } from '../src/features/menu-import/domain/importRows.ts';

// Real menus typed from photos. itemsOnPage is the count of priced lines on the
// printed menu; rows is one row per size. Every item must survive the import.
const MENUS: Array<{ file: string; itemsOnPage: number; rows: number; errors?: number }> = [
  { file: 'rokna', itemsOnPage: 70, rows: 81 },
  { file: 'pizzacorner', itemsOnPage: 48, rows: 71 },
  { file: 'crepecorner', itemsOnPage: 45, rows: 45 },
  { file: 'teby', itemsOnPage: 14, rows: 23 },
  { file: 'mat3amna', itemsOnPage: 17, rows: 27 },
  { file: 'misk', itemsOnPage: 34, rows: 40 },
  { file: 'moka', itemsOnPage: 25, rows: 25 },
  { file: 'opa', itemsOnPage: 45, rows: 74 },
  { file: 'grill', itemsOnPage: 19, rows: 19 },
  { file: 'naggar', itemsOnPage: 20, rows: 20 },
  // the printed menu has a dash instead of a price for one item: flagged, rest imported
  { file: 'plainmenu', itemsOnPage: 29, rows: 29, errors: 1 },
];

for (const menu of MENUS) {
  test(`real menu ${menu.file}: every item on the page is imported`, () => {
    const url = new URL(`./fixtures/menus/${menu.file}.csv`, import.meta.url);
    const preview = previewImport(parseDelimited(readFileSync(url, 'utf8')));
    assert.equal(preview.headerOk, true);
    assert.equal(preview.errorCount, menu.errors ?? 0);
    assert.equal(preview.validCount, menu.rows);
    assert.equal(preview.products.length, menu.itemsOnPage);
  });
}

test('real menu plainmenu: the dash row is the one flagged, as a price problem', () => {
  const url = new URL('./fixtures/menus/plainmenu.csv', import.meta.url);
  const preview = previewImport(parseDelimited(readFileSync(url, 'utf8')));
  const bad = preview.rows.filter((row) => row.errors.length > 0);
  assert.deepEqual(bad.map((row) => row.errors), [['priceInvalid']]);
  assert.match(bad[0]?.cells.join('|') ?? '', /سجق/);
});
