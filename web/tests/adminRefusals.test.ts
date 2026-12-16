import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  costPiasters,
  parseEgpAmount,
  parsePolicy,
  parseRefusals,
  payersOf,
  refusalFailureFor,
  ruleFor,
  SPEC_DEFAULT,
} from '../src/features/admin-refusals/domain/refusals.ts';
import { mergeSteps } from '../src/features/admin-orders/data/order-row.ts';

const row = {
  outcome_id: 'f0000000-0000-4000-8000-000000000001',
  at: '2026-12-16T13:05:00+02:00',
  outcome: 'refused',
  reason: 'wrong_item',
  actor_role: 'rider',
  actor_name: 'Hassan',
  part_id: 'f0000000-0000-4000-8000-000000000002',
  order_id: 'f0000000-0000-4000-8000-000000000003',
  order_code: 'MK-4F21A0',
  derived_status: 'on_the_way',
  customer_name: 'Ali',
  vendor_name: { ar: 'مشويات النيل', en: 'Nile Grill' },
  fee_piasters: 3125,
  food_piasters: 5000,
  returnable_piasters: 0,
  payer_fee: 'customer',
  payer_food: 'platform',
  payer_returnable: null,
};

test('a decision row parses as one part: amounts, payers and the order summary', () => {
  const parsed = parseRefusals({ rows: [row] })[0]!;
  assert.equal(parsed.partId, row.part_id);
  assert.equal(parsed.reason, 'wrong_item');
  assert.equal(parsed.actorRole, 'rider');
  assert.equal(parsed.vendorNameEn, 'Nile Grill');
  assert.equal(parsed.vendorNameAr, 'مشويات النيل');
  // the summary column is read, and it is the order's word, not the part's
  assert.equal(parsed.derivedStatus, 'on_the_way');
  assert.equal(costPiasters(parsed), 8125);
  assert.deepEqual(payersOf(parsed), ['customer', 'platform']);
});

test('a missing payer is not a payer, and a missing summary is empty', () => {
  const parsed = parseRefusals({ rows: [{ ...row, payer_food: null, payer_fee: null, derived_status: null }] })[0]!;
  assert.deepEqual(payersOf(parsed), []);
  assert.equal(parsed.derivedStatus, '');
  assert.equal(parseRefusals(null).length, 0);
});

test('the server code becomes a failure the screen words, never server prose', () => {
  assert.equal(refusalFailureFor({ message: 'admin_orders:not_admin' }), 'notAllowed');
  assert.equal(refusalFailureFor({ message: 'outcome:not_recorded' }), 'notRecorded');
  assert.equal(refusalFailureFor({ message: 'outcome:not_changeable' }), 'notChangeable');
  assert.equal(refusalFailureFor({ message: 'refusal_policy:unknown_payer' }), 'unknownPayer');
  assert.equal(refusalFailureFor({ message: 'money:exceeds_balance' }), 'exceedsBalance');
  // anything else, including a dropped connection, is "try again"
  assert.equal(refusalFailureFor({ message: 'TypeError: Failed to fetch' }), 'unavailable');
  assert.equal(refusalFailureFor(null), 'unavailable');
});

test('an empty map is the spec, not a broken screen', () => {
  const policy = parsePolicy({ reasons: [], payers: [], rules: [] });
  assert.equal(policy.rules.length, 0);
  // the three lines the screen prints in place of the empty table
  assert.deepEqual(
    SPEC_DEFAULT.map((line) => `${line.costLine}/${line.itemClass}/${line.payer}`),
    ['delivery_fee/any/customer', 'food/non_returnable/customer', 'food/returnable/none'],
  );
  assert.equal(parsePolicy(null).rules.length, 0);
});

test('the rule in force: exact triple first, then any-reason, else the spec', () => {
  const policy = parsePolicy({
    rules: [
      { id: 'r1', reason: null, cost_line: 'food', item_class: 'returnable', payer: 'platform' },
      { id: 'r2', reason: 'theft', cost_line: 'food', item_class: 'returnable', payer: 'rider' },
      { id: 'r3', reason: 'theft', cost_line: 'food', item_class: 'any', payer: 'vendor' },
    ],
  });
  assert.equal(ruleFor(policy, 'theft', 'food', 'returnable')?.payer, 'rider');
  // a reason with no row of its own falls to the any-reason row, not to the spec
  assert.equal(ruleFor(policy, 'damaged', 'food', 'returnable')?.payer, 'platform');
  // a triple with no row at all returns null, and the caller uses the item rule
  assert.equal(ruleFor(policy, 'theft', 'delivery_fee', 'any'), null);
});

test('the orders status filter never offers a code derived_status cannot carry', () => {
  const steps = mergeSteps([
    { code: 'placed', position: 10, is_terminal: false, kind: 'normal' },
    { code: 'cancelled', position: 90, is_terminal: true, kind: 'cancel' },
    { code: 'refused', position: 92, is_terminal: true, kind: 'cancel' },
    { code: 'rejected', position: 91, is_terminal: true, kind: 'reject' },
  ]);
  assert.deepEqual(steps.map((step) => step.code), ['placed', 'cancelled']);
});

test('an amount the admin typed reads in piasters, however it was typed', () => {
  assert.equal(parseEgpAmount('105'), 10500);
  assert.equal(parseEgpAmount(' 105.5 '), 10550);
  // a comma is what a lot of people type for a decimal, and an Arabic keyboard
  // produces Arabic-Indic digits
  assert.equal(parseEgpAmount('105,5'), 10550);
  assert.equal(parseEgpAmount('١٠٥'), 10500);
  assert.equal(parseEgpAmount('۱۰۵'), 10500);
  // anything it cannot read is null, so the panel can say so rather than do nothing
  assert.equal(parseEgpAmount(''), null);
  assert.equal(parseEgpAmount('0'), null);
  assert.equal(parseEgpAmount('abc'), null);
  assert.equal(parseEgpAmount('10.555'), null);
});
