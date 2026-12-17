import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  canRefusePart,
  chosenPartId,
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
  // a row without the refusal columns still reads as a delivery bag nobody held
  assert.equal(parts[0]?.fulfilment, 'delivery');
  assert.equal(parts[0]?.isHeld, false);
});

test('the part rows carry the fulfilment and the hold the server decides on', () => {
  const parts = parseParts([
    { id: 'p1', status_code: 'ready_for_pickup', fulfilment: 'pickup', is_held: false, vendors: null },
    { id: 'p2', status_code: 'picked_up', fulfilment: 'delivery', is_held: true, vendors: null },
  ]);
  assert.equal(parts[0]?.fulfilment, 'pickup');
  assert.equal(parts[1]?.isHeld, true);
});

/**
 * The panel used to offer every part of the order, and order_part_outcome
 * (0214) answers wrong_step for a bag that is not at the door and part_held for
 * a held one - so the admin picked a part and got a failure for a call the
 * screen could have known would not go through.
 */
/**
 * The panel refreshes under the admin's hands, so the part they picked can stop
 * being refusable while it is selected. A stale id must not survive: Confirm
 * would stay enabled and submit a part the server rejects, while the select
 * renders the first option and so shows a different bag as chosen.
 */
test('a selected part that leaves the window is dropped, not submitted', () => {
  const part = (id: string, statusCode = 'picked_up') => ({
    id,
    vendorNameAr: 'أ',
    vendorNameEn: id,
    statusCode,
    fulfilment: 'delivery' as const,
    isHeld: false,
  });
  const both = [part('a'), part('b')];
  // the admin's pick stands while it is still offered
  assert.equal(chosenPartId(both, 'b'), 'b');
  // it stops being offered: the panel moves to the one that is left
  assert.equal(chosenPartId([part('a')], 'b'), 'a');
  // nothing left: no choice at all, so Confirm is disabled rather than wrong
  assert.equal(chosenPartId([], 'b'), null);
  // no pick yet: the first offered part
  assert.equal(chosenPartId(both, null), 'a');
  assert.equal(chosenPartId([], null), null);
});

test('only the part the server would accept is offered', () => {
  const part = (statusCode: string, fulfilment: 'delivery' | 'pickup' = 'delivery', isHeld = false) => ({
    id: 'p',
    vendorNameAr: 'أ',
    vendorNameEn: 'A',
    statusCode,
    fulfilment,
    isHeld,
  });
  // a delivery part is at the door at picked_up or on_the_way, and nowhere else
  assert.equal(canRefusePart(part('picked_up')), true);
  assert.equal(canRefusePart(part('on_the_way')), true);
  for (const step of ['placed', 'accepted', 'ready', 'delivered', 'cancelled', 'refused']) {
    assert.equal(canRefusePart(part(step)), false, step);
  }
  // a pickup part is refused at the counter, not on the way
  assert.equal(canRefusePart(part('ready_for_pickup', 'pickup')), true);
  assert.equal(canRefusePart(part('picked_up', 'pickup')), false);
  assert.equal(canRefusePart(part('ready', 'pickup')), false);
  // a held part answers part_held, so it is not offered even in the window
  assert.equal(canRefusePart(part('picked_up', 'delivery', true)), false);
});
