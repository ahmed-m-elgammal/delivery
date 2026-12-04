import assert from 'node:assert/strict';
import { test } from 'node:test';
import { reasonProblem, refusalFailureFor, REFUSAL_REASON_MAX } from '../src/features/admin-orders/domain/refusal.ts';
import { parseParts } from '../src/features/admin-orders/data/refusal-api.ts';

const fail = (code: string) => refusalFailureFor({ code: 'P0001', message: `admin_orders:${code}` });

test('each server refusal code maps to its own failure', () => {
  assert.equal(fail('refusal_reason_too_long'), 'tooLong');
  assert.equal(fail('refusal_part_not_found'), 'partNotFound');
  assert.equal(fail('refusal_already_recorded'), 'alreadyRecorded');
  assert.equal(fail('refusal_part_closed'), 'closed');
  assert.equal(fail('not_admin'), 'notAllowed');
});

test('permission and unknown errors are not shown as server text', () => {
  assert.equal(refusalFailureFor({ code: '42501', message: 'permission denied' }), 'notAllowed');
  assert.equal(refusalFailureFor({ code: 'XX000', message: 'boom' }), 'unavailable');
  assert.equal(refusalFailureFor(null), 'unavailable');
  assert.equal(fail('something_new'), 'unavailable');
});

test('the reason is limited to 200 characters, counted after trimming', () => {
  assert.equal(reasonProblem('a'.repeat(REFUSAL_REASON_MAX)), null);
  assert.equal(reasonProblem(`  ${'a'.repeat(REFUSAL_REASON_MAX)}  `), null);
  assert.equal(reasonProblem('a'.repeat(REFUSAL_REASON_MAX + 1)), 'tooLong');
  assert.equal(reasonProblem(''), null);
});

test('part rows read the vendor name whether the join is an object or a list', () => {
  const parts = parseParts([
    { id: 'p1', status_code: 'placed', vendors: { name: { ar: 'أ', en: 'A' } } },
    { id: 'p2', status_code: 'ready', vendors: [{ name: { en: 'B' } }] },
    { id: 'p3', status_code: 'placed', vendors: null },
  ]);
  assert.equal(parts[0]?.vendorNameEn, 'A');
  assert.equal(parts[1]?.vendorNameAr, 'B');
  assert.equal(parts[2]?.vendorNameEn, '');
});
