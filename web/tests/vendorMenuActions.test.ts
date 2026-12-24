import assert from 'node:assert/strict';
import { test } from 'node:test';
import { menuActions } from '../src/features/menu/domain/menu-actions.ts';

test('the two imports sit behind a menu, and nothing else leaves the screen', () => {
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

test('the price list is not a destination any more: it opens over the grid', () => {
  const actions = menuActions({ photoImport: true });
  const hrefs = actions.imports.map((action) => action.href);
  assert.equal(hrefs.includes('/menu/edit/'), false);
  assert.equal('primary' in actions, false);
});
