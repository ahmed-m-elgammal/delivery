import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parsePoundsToPiasters, piastersToPoundsInput } from '../src/features/admin-money/domain/amount.ts';
import { MoneyError, failureFromUnknown, failureOf } from '../src/features/admin-money/domain/money-error.ts';

test('typed pounds become integer piasters by digits, never floats', () => {
  assert.equal(parsePoundsToPiasters('150'), 15000);
  assert.equal(parsePoundsToPiasters('150.5'), 15050);
  assert.equal(parsePoundsToPiasters('150,50'), 15050);
  assert.equal(parsePoundsToPiasters('0.29'), 29);
  assert.equal(parsePoundsToPiasters(' 1 000 '), 100000);
  assert.equal(parsePoundsToPiasters('19.99'), 1999);
});

test('anything that is not a positive amount with at most two decimals is refused', () => {
  for (const bad of ['', '0', '0.00', '-5', '1.234', 'abc', '1e3', '١٢٣', '1.', '.5', '1234567890']) {
    assert.equal(parsePoundsToPiasters(bad), null, bad);
  }
});

test('the settle-everything amount round-trips', () => {
  for (const piasters of [1, 29, 100, 15050, 7500, 100000]) {
    assert.equal(parsePoundsToPiasters(piastersToPoundsInput(piasters)), piasters);
  }
});

test('failureOf maps the server codes to one reason each', () => {
  assert.equal(failureOf({ message: 'admin_money:exceeds_balance' }), 'exceedsBalance');
  assert.equal(failureOf({ message: 'admin_money:user_not_found' }), 'userNotFound');
  assert.equal(failureOf({ message: 'admin_money:not_admin' }), 'notAdmin');
  assert.equal(failureOf({ code: '42501', message: 'permission denied' }), 'notAdmin');
  assert.equal(failureOf({ message: 'admin_money:something_new' }), 'failed');
  assert.equal(failureOf(null), 'failed');
});

test('failureFromUnknown keeps typed errors and hides raw ones', () => {
  assert.equal(failureFromUnknown(new MoneyError('noAccount')), 'noAccount');
  assert.equal(failureFromUnknown(new Error('boom')), 'failed');
});
