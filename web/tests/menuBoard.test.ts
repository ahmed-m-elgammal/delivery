import assert from 'node:assert/strict';
import { foldMenuText } from '../src/features/menu/domain/menu.ts';
import { test } from 'node:test';
import {
  canDrag,
  isDropTarget,
  layoutMenuBoard,
  moveTargets,
  resolveDrop,
} from '../src/features/menu-board/domain/board.ts';
import type { MenuCategory, MenuItem } from '../src/features/menu/domain/menu.ts';

const sections: MenuCategory[] = [
  { id: 's-grill', nameAr: 'مشاوي', nameEn: 'Grills' },
  { id: 's-side', nameAr: 'جانبي', nameEn: 'Sides' },
  { id: 's-drink', nameAr: 'مشروبات', nameEn: 'Drinks' },
];

const item = (id: string, categoryId: string | null, pendingEdit = false): MenuItem => ({
  id,
  categoryId,
  nameAr: id,
  nameEn: id,
  available: true,
  needsPreparation: true,
  pendingEdit,
  pendingCategoryId: null,
  imageKey: '',
  pendingPhotoKey: '',
  pendingPhotoRemoved: false,
  sortOrder: 1,
  variants: [{ id: `${id}-v`, labelAr: '', labelEn: '', pricePiasters: 1000 }],
});

test('one column per section, each item in its own section', () => {
  const layout = layoutMenuBoard(sections, [
    item('kebab', 's-grill'),
    item('rice', 's-side'),
    item('tea', 's-drink'),
    item('kofta', 's-grill'),
  ]);
  assert.deepEqual(layout.columns.map((column) => column.category.id), ['s-grill', 's-side', 's-drink']);
  assert.deepEqual(layout.columns[0]?.items.map((row) => row.id), ['kebab', 'kofta']);
  assert.deepEqual(layout.columns[1]?.items.map((row) => row.id), ['rice']);
  assert.deepEqual(layout.loose, []);
});

test('an item in no section is shown, not dropped', () => {
  const layout = layoutMenuBoard(sections, [item('kebab', 's-grill'), item('orphan', null)]);
  assert.deepEqual(layout.loose.map((row) => row.id), ['orphan']);
});

test('an item whose section the vendor no longer has is shown too', () => {
  const layout = layoutMenuBoard(sections, [item('stale', 's-gone')]);
  assert.deepEqual(layout.loose.map((row) => row.id), ['stale']);
  assert.equal(layout.columns.every((column) => column.items.length === 0), true);
});

test('a drop on another section is a move to that section', () => {
  const kebab = item('kebab', 's-grill');
  const decision = resolveDrop(kebab, { kind: 'section', categoryId: 's-side' }, sections);
  assert.equal(decision.kind, 'move');
  assert.equal(decision.kind === 'move' ? decision.to.nameEn : '', 'Sides');
});

test('a drop on the section the item already sits in changes nothing', () => {
  const decision = resolveDrop(item('kebab', 's-grill'), { kind: 'section', categoryId: 's-grill' }, sections);
  assert.deepEqual(decision, { kind: 'blocked', reason: 'sameSection' });
});

test('an item with a proposal already waiting cannot be carried or dropped', () => {
  const waiting = item('kebab', 's-grill', true);
  assert.equal(canDrag(waiting), false);
  assert.deepEqual(resolveDrop(waiting, { kind: 'section', categoryId: 's-side' }, sections), {
    kind: 'blocked',
    reason: 'pending',
  });
});

test('a section the vendor does not have is not a target', () => {
  const kebab = item('kebab', 's-grill');
  assert.equal(isDropTarget(kebab, 's-gone', sections), false);
  assert.equal(isDropTarget(kebab, 's-side', sections), true);
  assert.equal(isDropTarget(kebab, 's-grill', sections), false);
  assert.deepEqual(resolveDrop(kebab, { kind: 'section', categoryId: 's-gone' }, sections), {
    kind: 'blocked',
    reason: 'unknownSection',
  });
});

test('an item dropped on nothing is a no-op', () => {
  assert.deepEqual(resolveDrop(item('kebab', 's-grill'), null, sections), { kind: 'none' });
});

test('the keyboard path offers every other section and never its own', () => {
  const kebab = item('kebab', 's-grill');
  assert.deepEqual(moveTargets(kebab, sections).map((section) => section.id), ['s-side', 's-drink']);
  assert.deepEqual(moveTargets(item('kebab', 's-grill', true), sections), []);
});

test('the board search folds alef forms the way the database does', () => {
  const name = 'أم علي';
  assert.equal(foldMenuText(name).includes(foldMenuText('ام')), true);
  assert.equal(foldMenuText('شاورما فراخ').includes(foldMenuText('فراخ')), true);
  assert.equal(foldMenuText('بطاطس').includes(foldMenuText('سلطة')), false);
});

test('the board search folds ة and ه, and ى and ي', () => {
  assert.equal(foldMenuText('سلطة').includes(foldMenuText('سلطه')), true);
  assert.equal(foldMenuText('مشاوي').includes(foldMenuText('مشاوى')), true);
});
