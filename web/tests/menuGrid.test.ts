// The grid's rules, without a browser: which catalog a row sits in, which
// columns exist before an admin approves anything, and what the two add buttons
// build. The writes themselves are the import's, so the last test here proves an
// added item becomes exactly the proposal an imported one becomes.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { MenuCategory, MenuItem } from '../src/features/menu/domain/menu.ts';
import { columnByKey, columnExists, namesColumn, parsePendingRow, planGrid } from '../src/features/menu-board/domain/grid.ts';
import {
  draftKey,
  withDraftColumn,
  withoutLiveColumns,
  type DraftColumn,
} from '../src/features/menu-board/domain/draftColumns.ts';
import { checkNewItem, emptyNewItem, sectionName } from '../src/features/menu-board/domain/newItem.ts';
import { buildProposal } from '../src/features/menu-import/domain/proposals.ts';

const categories: MenuCategory[] = [
  { id: 'c-sandwiches', nameAr: 'سندوتشات', nameEn: 'Sandwiches' },
  { id: 'c-drinks', nameAr: 'مشروبات', nameEn: 'Drinks' },
];

const item = (id: string, categoryId: string | null, available = true): MenuItem => ({
  id,
  categoryId,
  nameAr: id,
  nameEn: id,
  available,
  needsPreparation: true,
  pendingEdit: false,
  pendingCategoryId: null,
  imageKey: '',
  pendingPhotoKey: '',
  pendingPhotoRemoved: false,
  sortOrder: 1,
  variants: [{ id: `${id}-v`, labelAr: '', labelEn: '', pricePiasters: 1000 }],
});

const pendingRow = (id: string, name: string, sectionAr: string, sectionEn: string, price = 2500) => ({
  editId: id,
  nameAr: name,
  nameEn: name,
  sectionAr,
  sectionEn,
  pricePiasters: price,
});

test('one column per catalog, in the shop order, with its items as rows', () => {
  const grid = planGrid({
    categories,
    items: [item('shawarma', 'c-sandwiches'), item('pepsi', 'c-drinks'), item('kofta', 'c-sandwiches')],
    pending: [],
    drafts: [],
  });
  assert.deepEqual(grid.columns.map((column) => column.categoryId), ['c-sandwiches', 'c-drinks']);
  assert.deepEqual(grid.columns[0]?.items.map((row) => row.id), ['shawarma', 'kofta']);
  assert.deepEqual(grid.columns[1]?.items.map((row) => row.id), ['pepsi']);
  assert.equal(grid.columns.every((column) => column.waiting === false), true);
  assert.deepEqual(grid.loose, []);
});

test('an item in no catalog keeps a column of its own and is never dropped', () => {
  const grid = planGrid({
    categories,
    items: [item('shawarma', 'c-sandwiches'), item('orphan', null), item('stale', 'c-gone')],
    pending: [],
    drafts: [],
  });
  assert.deepEqual(grid.loose.map((row) => row.id), ['orphan', 'stale']);
});

test('a new item waiting for approval shows in the catalog its proposal names', () => {
  const grid = planGrid({
    categories,
    items: [],
    pending: [pendingRow('e1', 'شاورما جديدة', 'سندوتشات', 'Sandwiches')],
    drafts: [],
  });
  assert.deepEqual(grid.columns[0]?.pending.map((row) => row.editId), ['e1']);
  assert.equal(grid.columns.length, 2);
});

test('a proposal naming a section the shop does not have yet opens a column for it', () => {
  const grid = planGrid({
    categories,
    items: [],
    pending: [pendingRow('e1', 'كوكاكولا', 'مياه', 'Water')],
    drafts: [],
  });
  const waiting = grid.columns[grid.columns.length - 1];
  assert.equal(waiting?.waiting, true);
  assert.equal(waiting?.categoryId, null);
  assert.equal(waiting?.nameAr, 'مياه');
  assert.deepEqual(waiting?.pending.map((row) => row.editId), ['e1']);
});

test('a proposal with no section at all is not invented into a column', () => {
  const grid = planGrid({
    categories,
    items: [],
    pending: [pendingRow('e1', 'حاجة', '', '')],
    drafts: [],
  });
  assert.equal(grid.columns.length, 2);
  assert.deepEqual(grid.loosePending.map((row) => row.editId), ['e1']);
});

test('a column the shop added shows until a catalog carries its name, then folds into it', () => {
  const drafts: DraftColumn[] = [{ key: draftKey('مشروبات', ''), nameAr: 'مشروبات', nameEn: '' }];
  const before = planGrid({ categories, items: [], pending: [], drafts });
  assert.equal(before.columns.length, 2, 'a draft whose name a live catalog already carries is not shown twice');

  const added: DraftColumn[] = [{ key: draftKey('حلويات', ''), nameAr: 'حلويات', nameEn: '' }];
  const after = planGrid({ categories, items: [], pending: [], drafts: added });
  assert.equal(after.columns.length, 3);
  assert.equal(after.columns[2]?.waiting, true);
  assert.equal(after.columns[2]?.key, 'draft:حلويات');
});

test('a queued item lands in the column the shop added, not in a second column of the same name', () => {
  const drafts: DraftColumn[] = [{ key: draftKey('مياه', ''), nameAr: 'مياه', nameEn: '' }];
  const grid = planGrid({
    categories,
    items: [],
    pending: [pendingRow('e1', 'كوكاكولا', 'مياه', '')],
    drafts,
  });
  const water = grid.columns.filter((column) => column.nameAr === 'مياه');
  assert.equal(water.length, 1);
  assert.deepEqual(water[0]?.pending.map((row) => row.editId), ['e1']);
});

test('a row counts the items it holds beyond the rows already read', () => {
  const grid = planGrid({ categories, items: [], pending: [], drafts: [], more: { 'c-drinks': 12 } });
  assert.equal(grid.columns[1]?.more, 12);
});

test('names match across the two languages, folded the way the database folds them', () => {
  assert.equal(namesColumn(pendingRow('e', 'x', 'سندوتشات', ''), { nameAr: 'سندوتشات', nameEn: 'Sandwiches' }), true);
  assert.equal(namesColumn(pendingRow('e', 'x', '', 'Sandwiches'), { nameAr: 'سندوتشات', nameEn: 'Sandwiches' }), true);
  assert.equal(namesColumn(pendingRow('e', 'x', 'مشروبات', ''), { nameAr: 'سندوتشات', nameEn: 'Sandwiches' }), false);
});

test('a pending proposal is read the way PostgREST returns it', () => {
  const row = parsePendingRow({
    id: 'e9',
    proposed: {
      name: { ar: 'شاورما', en: 'Shawarma' },
      category: { ar: 'سندوتشات' },
      variants: [{ price: 4500 }],
    },
  });
  assert.deepEqual(row, {
    editId: 'e9',
    nameAr: 'شاورما',
    nameEn: 'Shawarma',
    sectionAr: 'سندوتشات',
    sectionEn: '',
    pricePiasters: 4500,
  });
});

test('a column is found by its key, and a key that is gone answers nothing', () => {
  const grid = planGrid({ categories, items: [], pending: [], drafts: [] });
  assert.equal(columnByKey(grid, 'category:c-drinks')?.nameEn, 'Drinks');
  assert.equal(columnByKey(grid, 'draft:gone'), null);
  assert.equal(columnByKey(grid, null), null);
});

test('adding a column needs a name and refuses the same name twice', () => {
  const empty = withDraftColumn([], '  ', '');
  assert.equal(empty.problem, 'nameMissing');

  const first = withDraftColumn([], '', 'Bakery');
  assert.equal(first.problem, null);
  assert.equal(first.added?.nameEn, 'Bakery');

  const twice = withDraftColumn(first.columns, 'bakery', '');
  assert.equal(twice.problem, 'duplicate');
  assert.equal(twice.columns.length, 1);
});

test('a draft column is dropped once a live catalog carries its name', () => {
  const drafts: DraftColumn[] = [
    { key: draftKey('حلويات', ''), nameAr: 'حلويات', nameEn: '' },
    { key: draftKey('', 'Bakery'), nameAr: '', nameEn: 'Bakery' },
  ];
  const kept = withoutLiveColumns(drafts, [{ nameAr: 'حلويات', nameEn: 'Sweets' }]);
  assert.deepEqual(kept.map((column) => column.nameEn), ['Bakery']);
});

test('a draft goes when a live catalog matches it in the other language', () => {
  // the draft was typed in English, the catalog is known by its Arabic name:
  // comparing only the name the draft was keyed on would leave it behind, and it
  // would come back as an empty column the day the catalog is archived
  const drafts: DraftColumn[] = [{ key: draftKey('', 'Sweets'), nameAr: '', nameEn: 'Sweets' }];
  assert.deepEqual(withoutLiveColumns(drafts, [{ nameAr: 'حلو', nameEn: 'Desserts' }]).length, 1);
  assert.deepEqual(withoutLiveColumns(drafts, [{ nameAr: '', nameEn: 'Sweets' }]).length, 0);
  assert.deepEqual(withoutLiveColumns(drafts, [{ nameAr: 'حلويات', nameEn: 'Sweets' }]).length, 0);
});

test('a column name already in the grid is refused, live or waiting', () => {
  const grid = planGrid({
    categories,
    items: [],
    pending: [],
    drafts: [{ key: draftKey('حلويات', ''), nameAr: 'حلويات', nameEn: '' }],
  });
  assert.equal(columnExists(grid.columns, '', 'Sandwiches'), true, 'a live catalog, in the other language');
  assert.equal(columnExists(grid.columns, 'سندوتشات', ''), true);
  assert.equal(columnExists(grid.columns, 'حلويات', ''), true, 'a column the shop added');
  assert.equal(columnExists(grid.columns, 'Bakery', ''), false);
});

test('an added item needs a name in one language and a price above zero', () => {
  const parse = (raw: string) => {
    const value = Number(raw);
    return Number.isFinite(value) && raw.trim() !== '' ? Math.round(value * 100) : null;
  };
  assert.equal(checkNewItem(emptyNewItem, 'سندوتشات', parse).ok, false);
  assert.deepEqual(checkNewItem({ nameAr: '', nameEn: '', price: '45' }, 'x', parse), {
    ok: false,
    problem: 'nameMissing',
  });
  assert.deepEqual(checkNewItem({ nameAr: 'شاورما', nameEn: '', price: '' }, 'x', parse), {
    ok: false,
    problem: 'priceBad',
  });
  assert.deepEqual(checkNewItem({ nameAr: 'شاورما', nameEn: '', price: '0' }, 'x', parse), {
    ok: false,
    problem: 'priceBad',
  });
  const good = checkNewItem({ nameAr: 'شاورما', nameEn: '', price: '45' }, 'سندوتشات', parse);
  assert.equal(good.ok, true);
  if (!good.ok) return;
  assert.deepEqual(good.product, {
    nameAr: 'شاورما',
    nameEn: '',
    category: 'سندوتشات',
    photoRef: null,
    variants: [{ line: 1, size: '', pricePiasters: 4500, available: true }],
  });
});

test('an added item becomes exactly the proposal an imported one becomes', () => {
  const check = checkNewItem({ nameAr: '', nameEn: 'Shawarma', price: '45' }, 'Sandwiches', (raw) =>
    Math.round(Number(raw) * 100),
  );
  assert.equal(check.ok, true);
  if (!check.ok) return;
  const proposal = buildProposal(check.product);
  assert.deepEqual(proposal, {
    name: { en: 'Shawarma' },
    category: { en: 'Sandwiches' },
    is_available: true,
    photo_ref: null,
    variants: [{ label: null, price: 4500, is_available: true }],
  });
});

test('the section a typed item names is the one the database can match', () => {
  assert.equal(sectionName('سندوتشات', 'Sandwiches'), 'سندوتشات');
  assert.equal(sectionName('', 'Sandwiches'), 'Sandwiches');
  assert.equal(sectionName('  ', '  '), '');
});
