import assert from 'node:assert/strict';
import { test } from 'node:test';
import { isIrreversible, needsConfirm } from '../src/lib/row-actions.ts';

test('a destructive row action asks before it runs', () => {
  assert.equal(needsConfirm('delete'), true);
  assert.equal(needsConfirm('turnOff'), true);
});

test('a reversible row action does not ask', () => {
  assert.equal(needsConfirm('turnOn'), false);
  assert.equal(needsConfirm('edit'), false);
});

test('only deleting is irreversible, so only it takes the strongest weight', () => {
  assert.equal(isIrreversible('delete'), true);
  assert.equal(isIrreversible('turnOff'), false);
  assert.equal(isIrreversible('turnOn'), false);
  assert.equal(isIrreversible('edit'), false);
});
