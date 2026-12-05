import assert from 'node:assert/strict';
import { test } from 'node:test';
import { menuActions } from '../src/features/menu/domain/menu-actions.ts';

test('the price edit is the one primary action on the menu screen', () => {
  const { primary } = menuActions();
  assert.equal(primary.href, '/menu/edit/');
  assert.equal(primary.key, 'menu.quickLink');
});

test('the two imports sit behind a menu, not next to the primary', () => {
  const { imports } = menuActions({ photoImport: true });
  assert.deepEqual(
    imports.map((action) => action.href),
    ['/menu/import/', '/menu/photo/'],
  );
});

test('the photo import is only offered when its build flag is on', () => {
  const { imports } = menuActions();
  assert.deepEqual(
    imports.map((action) => action.href),
    ['/menu/import/'],
  );
});

test('nothing but the price edit is offered as a primary', () => {
  const actions = menuActions({ photoImport: true });
  const all = [actions.primary, ...actions.imports];
  assert.equal(all.length, 3);
  assert.equal(all.filter((action) => action.href === '/menu/edit/').length, 1);
});
