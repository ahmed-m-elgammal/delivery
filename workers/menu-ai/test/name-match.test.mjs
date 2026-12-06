#!/usr/bin/env node
// Holds the name allowance to three promises: it is a hand-written list that
// cannot grow quietly, every pair names a row the fixtures actually contain and
// a reading that was actually returned, and it changes nothing but the name
// match - not a price, not a row count.

import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import assert from 'node:assert/strict';
import { NAME_ALLOWANCE } from './name-allowance.mjs';
import { matchRows } from './name-match.mjs';

const REPO = join(import.meta.dirname, '..', '..', '..');
const CSV = join(REPO, 'web/tests/fixtures/menus/plainmenu.csv');
const printedRows = readFileSync(CSV, 'utf8')
  .split('\n')
  .slice(1)
  .filter((line) => line.trim() !== '')
  .map((line) => {
    const [name, , , , price] = line.split(',');
    return { name: name ?? '', price: price ?? '' };
  });
const printedNames = printedRows.map((row) => row.name.replace(/\s+/g, ''));
const squash = (name) => String(name).replace(/\s+/g, '');
const withPiasters = (rows) => rows.map((row) => ({ ...row, piasters: row.price === '' ? null : Number(row.price) * 100 }));

// 1. The list is pinned. A new pair is a deliberate edit: it fails here until the
//    pin below is changed in the same commit, so nobody can quietly widen it.
const PINNED = [
  ['مياة صغيرة', 'ماء صغيرة'],
  ['مياة كبيرة', 'ماء كبيرة'],
];
assert.deepEqual(
  NAME_ALLOWANCE.map((pair) => [pair.printed, pair.read]),
  PINNED,
  'the name allowance changed. If that is deliberate, update PINNED here and say in the commit why the row was added or removed',
);

// 2. Every pair names a printed row the fixtures contain, and a reading that is
//    not itself a printed row - otherwise it is not an allowance, it is a typo.
for (const pair of NAME_ALLOWANCE) {
  assert.ok(printedNames.includes(squash(pair.printed)), `the allowance names ${pair.printed}, which is not a row in plainmenu.csv`);
  assert.ok(!printedNames.includes(squash(pair.read)), `the allowance reads ${pair.read}, which is already a printed row, so it needs no allowance`);
  assert.notEqual(squash(pair.printed), squash(pair.read), 'an allowance pair with both sides the same says nothing');
  assert.ok((pair.reason ?? '').length >= 15, `the allowance pair ${pair.read} has no usable reason`);
  assert.match(pair.seen ?? '', /run \d{8,}/, `the allowance pair ${pair.read} does not say which run returned that reading`);
}

// Both spellings must have real fixture provenance: printed CSV above, observed
// response rows below. A run id in prose is not enough to establish membership.
const observed = JSON.parse(readFileSync(join(REPO, 'workers/menu-ai/test/fixtures/water-observed.json'), 'utf8'));
assert.equal(observed.source_run, 47624927880);
for (const allowed of NAME_ALLOWANCE) {
  const rows = observed.rows.filter((row) => row.name === allowed.read);
  assert.equal(rows.length, 1, 'the read side must occur once in the saved response fixture');
  const source = printedRows.find((row) => row.name === allowed.printed);
  assert.equal(rows[0].price, Number(source.price) * 100, 'observed price differs from the printed fixture price');
}

// 3. It matches the row, and the price on that row is still judged on its merits.
const printed = withPiasters(printedRows);
for (const pair of NAME_ALLOWANCE) {
const right = matchRows([{ name: pair.read, price: printedRows[printedNames.indexOf(squash(pair.printed))].price === '' ? null : Number(printedRows[printedNames.indexOf(squash(pair.printed))].price) * 100 }], printed);
assert.equal(right.pairs.filter((p) => p.row !== null).length, 1, 'the allowance no longer pairs the reading with the printed row');
assert.equal(right.wrongPrice.length, 0, 'the allowance changed how the price on its own row is judged');

// 4. The same row, read both ways at once, is one row: not two, and not one
//    made up. This is the double count the allowance could otherwise introduce.
const printedPrice = printed[printedNames.indexOf(squash(pair.printed))].piasters;
const twice = matchRows([{ name: pair.printed, price: printedPrice }, { name: pair.read, price: printedPrice }], printed);
const twiceMatched = twice.pairs.filter((p) => p.row !== null);
assert.equal(twiceMatched.length, 1, `reading the same row both ways matched it ${twiceMatched.length} times`);
assert.equal(new Set(twiceMatched.map((p) => p.row.name)).size, 1, 'the two spellings landed on two different printed rows');
assert.equal(twice.pairs.filter((p) => p.row === null).length, 1, 'the second spelling of a matched row should stay unmatched, and be reported as such');
assert.equal(twice.rightPrice.length, 1, 'the row was counted more than once among the prices that are right');

// 5. A wrong price on an allowed row is still a wrong price.
const wrong = matchRows([{ name: pair.read, price: (printedPrice ?? 0) + 100 }], printed);
assert.equal(wrong.wrongPrice.length, 1, 'the allowance hid a wrong price on the row it allows');

}

// 6. The allowance is applied in the name match only. No other file may import it.
const files = readdirSync(join(REPO, 'workers/menu-ai/test')).filter((name) => name.endsWith('.mjs') || name.endsWith('.ts'));
const importers = files.filter((name) => {
  if (name === 'name-allowance.mjs' || name === 'name-match.test.mjs') return false;
  return /from '\.\/name-allowance\.mjs'/.test(readFileSync(join(REPO, 'workers/menu-ai/test', name), 'utf8'));
});
assert.deepEqual(importers, ['name-match.mjs'], `the allowance is imported by ${importers.join(', ')}, and it belongs to the name match alone`);

console.log(`name allowance: ${NAME_ALLOWANCE.length} documented pair(s), ${printedRows.length} printed rows checked, wrong prices remain wrong; each printed row matched at most once`);
