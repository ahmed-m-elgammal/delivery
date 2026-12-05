import assert from 'node:assert/strict';
import { test } from 'node:test';
import { afterFailure, screenBody } from '../src/components/ui/stale-state.ts';
import { isNotAllowedFailure } from '../src/features/admin-money/domain/money-error.ts';

// The settlements and ops screens use the shared rule; these lock the two
// answers a money screen must never get wrong.
test('a session or permission refusal is the error state, never the stale banner', () => {
  for (const failure of ['notAdmin', 'notSignedIn'] as const) {
    assert.equal(isNotAllowedFailure(failure), true);
    const next = afterFailure(true, 'notAllowed');
    assert.deepEqual(next, { status: 'error', stale: false });
    assert.equal(screenBody(next), 'error');
  }
  assert.equal(isNotAllowedFailure('failed'), false);
});

test('a plain failure keeps rows that are already on screen and calls them old', () => {
  const withRows = afterFailure(true, 'failed');
  assert.deepEqual(withRows, { status: 'ready', stale: true });
  assert.equal(screenBody(withRows), 'rows');
  const firstLoad = afterFailure(false, 'failed');
  assert.deepEqual(firstLoad, { status: 'error', stale: false });
  assert.equal(screenBody(firstLoad), 'error');
});
