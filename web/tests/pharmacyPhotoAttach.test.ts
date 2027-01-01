// Attaching a shop's pictures to its items in bulk. The screen decides nothing on
// its own: it matches a map row to exactly one item or refuses the row, and these
// tests pin what would make that dangerous if it were wrong - a row that finds no
// item, a row that finds two, a picture from another shop, a picture that is
// already set, the same item claimed twice, and a run that is asked to replace.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  keyProblem,
  matchKey,
  planAttachment,
  rowsToAttach,
  rowsToFix,
  type MapRow,
  type ShopCategory,
  type ShopItem,
} from '../src/features/menu-photo-attach/domain/attachRows.ts';

const SHOP = '11111111-2222-3333-4444-555555555555';
const OTHER = '99999999-8888-7777-6666-555555555555';
const PHOTO = `menus/${SHOP}/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee.webp`;

const categories: ShopCategory[] = [
  { id: 'c1', nameEn: 'Beauty & Cosmetics', nameAr: 'تجميل' },
  { id: 'c2', nameEn: 'Vitamins', nameAr: 'فيتامينات' },
];

function item(id: string, nameEn: string, categoryId: string | null, imageKey = ''): ShopItem {
  return { id, nameEn, nameAr: '', categoryId, imageKey };
}

function row(line: number, name: string, category: string, photo = PHOTO): MapRow {
  return { line, name, category, photo };
}

const items: ShopItem[] = [
  item('i1', 'Eva Shampoo 250ml', 'c1'),
  item('i2', 'Vitamin C 1000mg', 'c2'),
  item('i3', 'Already Set Cream', 'c1', `menus/${SHOP}/11111111-1111-1111-1111-111111111111.webp`),
];

test('a row lands on the item with the same name and category', () => {
  const plan = planAttachment({ rows: [row(2, 'Eva Shampoo 250ml', 'Beauty & Cosmetics')], items, categories, vendorId: SHOP });
  assert.equal(plan.counts.attach, 1);
  assert.equal(rowsToAttach(plan)[0]?.itemId, 'i1');
});

test('spacing and case do not decide a match, but a different name does', () => {
  const plan = planAttachment({
    rows: [row(2, '  eva   shampoo 250ML ', 'beauty & cosmetics'), row(3, 'Eva Shampoo 500ml', 'Beauty & Cosmetics')],
    items,
    categories,
    vendorId: SHOP,
  });
  assert.equal(plan.counts.attach, 1);
  assert.equal(plan.counts.noItem, 1);
  assert.equal(rowsToFix(plan)[0]?.line, 3);
});

test('two items with the same name and category are refused, not guessed', () => {
  const twins = [...items, item('i9', 'Eva Shampoo 250ml', 'c1')];
  const plan = planAttachment({ rows: [row(2, 'Eva Shampoo 250ml', 'Beauty & Cosmetics')], items: twins, categories, vendorId: SHOP });
  assert.equal(plan.counts.ambiguous, 1);
  assert.equal(plan.toAttach, 0);
});

test('a picture filed under another shop is refused before any write', () => {
  const plan = planAttachment({
    rows: [row(2, 'Eva Shampoo 250ml', 'Beauty & Cosmetics', `menus/${OTHER}/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee.webp`)],
    items,
    categories,
    vendorId: SHOP,
  });
  assert.equal(plan.counts.badKey, 1);
});

test('a key that is not the shape the gateway serves is refused', () => {
  for (const bad of ['images/94475.webp', `menus/${SHOP}/nope.webp`, '', `library/${SHOP}/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee.webp`]) {
    assert.notEqual(keyProblem(bad, SHOP), null, bad);
  }
  assert.equal(keyProblem(PHOTO, SHOP), null);
});

test('an item that already has a picture is left alone unless replacing is asked for', () => {
  const photo = `menus/${SHOP}/22222222-2222-2222-2222-222222222222.webp`;
  const keep = planAttachment({ rows: [row(2, 'Already Set Cream', 'Beauty & Cosmetics', photo)], items, categories, vendorId: SHOP });
  assert.equal(keep.counts.alreadySet, 1);
  assert.equal(keep.toAttach, 0);
  const replace = planAttachment({
    rows: [row(2, 'Already Set Cream', 'Beauty & Cosmetics', photo)],
    items,
    categories,
    vendorId: SHOP,
    replaceExisting: true,
  });
  assert.equal(replace.counts.attach, 1);
  assert.equal(rowsToAttach(replace)[0]?.currentKey, items[2]?.imageKey);
});

test('an item that already points at this exact picture is not written again', () => {
  const same = `menus/${SHOP}/11111111-1111-1111-1111-111111111111.webp`;
  const plan = planAttachment({ rows: [row(2, 'Already Set Cream', 'Beauty & Cosmetics', same)], items, categories, vendorId: SHOP, replaceExisting: true });
  assert.equal(plan.counts.sameKey, 1);
  assert.equal(plan.toAttach, 0);
});

test('the same item claimed by two rows is written once', () => {
  const plan = planAttachment({
    rows: [
      row(2, 'Eva Shampoo 250ml', 'Beauty & Cosmetics'),
      row(3, 'Eva Shampoo 250ml', 'Beauty & Cosmetics', `menus/${SHOP}/33333333-3333-3333-3333-333333333333.webp`),
    ],
    items,
    categories,
    vendorId: SHOP,
  });
  assert.equal(plan.counts.attach, 1);
  assert.equal(plan.counts.duplicate, 1);
  assert.equal(rowsToAttach(plan).length, 1);
});

test('a row whose category is unknown finds no item', () => {
  const plan = planAttachment({ rows: [row(2, 'Eva Shampoo 250ml', 'Perfume')], items, categories, vendorId: SHOP });
  assert.equal(plan.counts.noItem, 1);
});

test('the plan counts every row it was given', () => {
  const plan = planAttachment({
    rows: [
      row(2, 'Eva Shampoo 250ml', 'Beauty & Cosmetics'),
      row(3, 'Nothing Here', 'Beauty & Cosmetics'),
      row(4, 'Vitamin C 1000mg', 'Vitamins', `menus/${OTHER}/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee.webp`),
    ],
    items,
    categories,
    vendorId: SHOP,
  });
  const counted = Object.values(plan.counts).reduce((sum, value) => sum + value, 0);
  assert.equal(counted, plan.rows.length);
  assert.equal(plan.toAttach, 1);
});

test('a category with no English name matches on the Arabic one', () => {
  const arabicOnly: ShopCategory[] = [{ id: 'c3', nameEn: '', nameAr: 'فيتامينات' }];
  const plan = planAttachment({
    rows: [row(2, 'Vitamin C 1000mg', 'فيتامينات')],
    items: [item('i7', 'Vitamin C 1000mg', 'c3')],
    categories: arabicOnly,
    vendorId: SHOP,
  });
  assert.equal(plan.counts.attach, 1);
});

test('matching folds runs of spaces on both sides', () => {
  assert.equal(matchKey('  Eva   Shampoo '), 'eva shampoo');
});

test('the demo fixture shows every way the screen can refuse', async () => {
  // QA's note on the approvals screen: a fixture that only shows the happy path
  // hides the states that break. This one has to carry all of them.
  const { createFixturePhotoAttachGateway } = await import(
    '../src/features/menu-photo-attach/data/fixture-photo-attach-gateway.ts'
  );
  const fixture = createFixturePhotoAttachGateway();
  const vendorId = fixture.shopId as string;
  const sample = await fixture.sampleMap?.();
  assert.ok(sample, 'the fixture has a sample map');
  const rows = sample.text
    .split('\n')
    .slice(1)
    .map((line, index) => {
      const [name, category, photo] = line.split(',');
      return { line: index + 2, name: name ?? '', category: category ?? '', photo: photo ?? '' };
    });
  const plan = planAttachment({
    rows,
    items: await fixture.items(vendorId),
    categories: await fixture.categories(vendorId),
    vendorId,
  });
  assert.equal(plan.counts.attach, 2);
  assert.equal(plan.counts.alreadySet, 1);
  assert.equal(plan.counts.ambiguous, 1);
  assert.equal(plan.counts.noItem, 1);
  assert.equal(plan.counts.badKey, 1);
  assert.equal(plan.counts.sameKey, 1);
  assert.equal(plan.counts.duplicate, 1);
  // every row gets exactly one answer: a status the fixture forgets cannot pass
  const summed = Object.values(plan.counts).reduce((total, value) => total + value, 0);
  assert.equal(summed, rows.length);
  assert.equal(plan.counts.notInBucket, 0);
  // and one of the rows that plan to attach points at a key the bucket does not hold
  const vitamin = rows[1]?.photo as string;
  assert.equal(await fixture.checkKey(vitamin), 'absent');
  assert.equal(await fixture.checkKey(rows[0]?.photo as string), 'present');
});
