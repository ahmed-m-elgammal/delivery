import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createPanelStartsOpen } from '../src/features/admin-vendors/presentation/create-panel.ts';

test('the add panel waits behind its button when there are vendors to look at', () => {
  assert.equal(createPanelStartsOpen(12), false);
  assert.equal(createPanelStartsOpen(1), false);
});

test('an empty list opens the add panel on its own', () => {
  assert.equal(createPanelStartsOpen(0), true);
});
