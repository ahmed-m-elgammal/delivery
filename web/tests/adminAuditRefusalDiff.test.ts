import assert from 'node:assert/strict';
import { test } from 'node:test';
import { describeDiff } from '../src/features/admin-audit/domain/audit.ts';

// The row admin_change_outcome writes (0216:200-208). The money_moved values
// are the ones the live run produced: customer food -8000, the vendor untouched.
const corrected = {
  part_id: 'p-1',
  old_reason: 'wrong_item',
  new_reason: 'damaged',
  old_payers: ['customer', 'customer', null],
  new_payers: ['platform', 'customer', 'vendor'],
  money_moved: [
    { account: 'customer', entry_type: 'refusal_food_due', amount: -8000 },
    { account: 'customer', entry_type: 'platform_fee', amount: 3125 },
  ],
};

test('a payers array reads as one statement per cost line, with no empty entry', () => {
  const pairs = describeDiff(corrected);
  const old = pairs.find((pair) => pair.key === 'old_payers')!;
  assert.deepEqual(old.segments, [
    { labelKey: 'admin.audit.costLine.delivery_fee', valueKey: 'admin.audit.payer.customer' },
    { labelKey: 'admin.audit.costLine.food', valueKey: 'admin.audit.payer.customer' },
  ]);
  // the null third slot is dropped, not printed as a trailing empty
  assert.equal(old.value, '');
  const next = pairs.find((pair) => pair.key === 'new_payers')!;
  assert.equal(next.segments?.length, 3);
  assert.equal(next.segments?.[2]?.labelKey, 'admin.audit.costLine.returnable');
  assert.equal(next.segments?.[2]?.valueKey, 'admin.audit.payer.vendor');
});

test('the money a correction moved is a statement, never a cut-off JSON fragment', () => {
  const money = describeDiff(corrected).find((pair) => pair.key === 'money_moved')!;
  assert.deepEqual(money.segments, [
    {
      labelKey: 'admin.audit.entryType.refusal_food_due',
      valueKey: 'admin.audit.account.customer',
      piasters: -8000,
    },
    {
      labelKey: 'admin.audit.entryType.platform_fee',
      valueKey: 'admin.audit.account.customer',
      piasters: 3125,
    },
  ]);
  assert.equal(money.value, '');
});

test('a correction that moved no money says so, and so does a cleared map', () => {
  const pairs = describeDiff({ money_moved: [], old_payers: [null, null, null] });
  assert.equal(pairs[0]?.segments, undefined);
  assert.equal(pairs[0]?.valueLabelKey, 'admin.audit.noMoney');
  assert.equal(pairs[1]?.valueLabelKey, 'admin.audit.payersNone');
});

test('a code no dictionary knows reads as words, not as a raw key', () => {
  const [pair] = describeDiff({
    money_moved: [{ account: 'courier_pool', entry_type: 'mystery_fee', amount: 100 }],
  });
  assert.deepEqual(pair?.segments, [
    { labelText: 'Mystery fee', valueText: 'Courier pool', piasters: 100 },
  ]);
});

test('the money_moved key keeps its label, so the row never shows a raw key', () => {
  const money = describeDiff({ money_moved: [] }).find((pair) => pair.key === 'money_moved')!;
  assert.equal(money.keyLabelKey, 'admin.audit.key.money_moved');
});

test('the order prints the code the server gave the row, and a part its short id', () => {
  const diff = {
    part_id: 'f0000000-1111-4000-8000-000000000002',
    order_id: 'f0000000-1111-4000-8000-000000000003',
  };
  // the feed resolves the code (0219, and order_code is 0134's rule), so the page
  // prints what it is given and holds no copy of the rule
  const pairs = describeDiff(diff, 'MK-000323');
  assert.equal(pairs[0]?.value, 'f0000000');
  assert.equal(pairs[1]?.value, 'MK-000323');
  // with no code from the server the id is shortened, never rebuilt
  assert.equal(describeDiff(diff)[1]?.value, 'f0000000');
  // a value that is not a uuid is left alone rather than mangled
  assert.equal(describeDiff({ order_id: 'MK-ABC123' }, 'MK-000323')[0]?.value, 'MK-ABC123');
});
