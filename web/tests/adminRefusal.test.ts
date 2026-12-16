import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  noteProblem,
  reasonProblem,
  refusalFailureFor,
  REFUSAL_REASON_MAX,
} from '../src/features/admin-orders/domain/refusal.ts';
import { parseParts } from '../src/features/admin-orders/data/refusal-api.ts';

const fail = (code: string) => refusalFailureFor({ code: 'P0001', message: `admin_orders:${code}` });

test('each server refusal code maps to its own failure', () => {
  // order_part_outcome (0214) and the admin guard (0053) raise two namespaces
  assert.equal(refusalFailureFor({ message: 'outcome:wrong_step' }), 'wrongStep');
  assert.equal(refusalFailureFor({ message: 'outcome:reason_not_allowed' }), 'reasonNotAllowed');
  assert.equal(refusalFailureFor({ message: 'outcome:part_held' }), 'held');
  assert.equal(refusalFailureFor({ message: 'outcome:already_recorded' }), 'alreadyRecorded');
  assert.equal(refusalFailureFor({ message: 'outcome:unknown_reason' }), 'unknownReason');
  assert.equal(refusalFailureFor({ message: 'outcome:not_changeable' }), 'closed');
  assert.equal(refusalFailureFor({ message: 'admin_orders:not_admin' }), 'notAllowed');
  assert.equal(refusalFailureFor({ message: 'admin_orders:refusal_part_not_found' }), 'partNotFound');
  assert.equal(fail('something_new'), 'unavailable');
});

test('permission and unknown errors are not shown as server text', () => {
  assert.equal(refusalFailureFor({ code: '42501', message: 'permission denied' }), 'notAllowed');
  assert.equal(refusalFailureFor({ code: 'XX000', message: 'boom' }), 'unavailable');
  assert.equal(refusalFailureFor(null), 'unavailable');
  assert.equal(fail('something_new'), 'unavailable');
});

test('the note is limited to 200 characters, and a reason code is required', () => {
  assert.equal(noteProblem('a'.repeat(REFUSAL_REASON_MAX)), null);
  assert.equal(noteProblem(`  ${'a'.repeat(REFUSAL_REASON_MAX)}  `), null);
  assert.equal(noteProblem('a'.repeat(REFUSAL_REASON_MAX + 1)), 'tooLong');
  assert.equal(noteProblem(''), null);
  // the code is what the payer map and the vendor read, so it is not optional
  assert.equal(reasonProblem(''), 'noReason');
  assert.equal(reasonProblem('  '), 'noReason');
  assert.equal(reasonProblem('wrong_item'), null);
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
