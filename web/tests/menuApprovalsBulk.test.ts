// Approving a store's queue in one go. The bar and the hook decide nothing:
// they build a list of the same per-item targets the single button sends and run
// them one after another. These tests pin the three things that would make a
// bulk action a break if they were wrong - it never spans two stores, it never
// sends a row the single button would refuse, and a refusal halfway leaves an
// honest count rather than a silent success.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { PendingEdit } from '../src/features/menu-approvals/domain/approvals.ts';
import {
  runBulkApproval,
  selectVendor,
  selectionVendor,
  targetsFor,
  toggleOne,
} from '../src/features/menu-approvals/domain/bulkApprove.ts';

function edit(id: string, vendorId: string, overrides: Partial<PendingEdit> = {}): PendingEdit {
  return {
    id,
    kind: 'new',
    catalog: null,
    changes: [],
    renameTo: null,
    moveToCategory: null,
    archive: false,
    preparation: null,
    optionGroups: null,
    optionsProblem: null,
    vendorId,
    vendorName: { en: vendorId, ar: vendorId },
    name: { en: id, ar: id },
    category: { en: 'Shelf', ar: 'رف' },
    variants: [],
    photoKey: null,
    submittedAt: '2027-01-01T12:00:00.000Z',
    ...overrides,
  };
}

const queue = [
  edit('a1', 'vendor-a'),
  edit('a2', 'vendor-a'),
  edit('b1', 'vendor-b'),
  edit('a3', 'vendor-a', { kind: 'change' }),
];

test('a selection is one store, and a second store is refused rather than merged', () => {
  let selected = new Set<string>();
  selected = toggleOne(queue, selected, 'a1');
  assert.equal(selectionVendor(queue, selected), 'vendor-a');
  // a row from another store does not join it
  selected = toggleOne(queue, selected, 'b1');
  assert.deepEqual([...selected], ['a1']);
  assert.equal(selectionVendor(queue, selected), 'vendor-a');
  // unticking is always allowed
  selected = toggleOne(queue, selected, 'a1');
  assert.equal(selected.size, 0);
});

test('a selection that somehow spans two stores reports no vendor, so it cannot be sent', () => {
  const mixed = new Set(['a1', 'b1']);
  assert.equal(selectionVendor(queue, mixed), null);
});

test('select all takes every pending row of that store and nothing else', () => {
  const all = selectVendor(queue, 'vendor-a');
  assert.deepEqual([...all].sort(), ['a1', 'a2', 'a3']);
  assert.equal(selectionVendor(queue, all), 'vendor-a');
});

test('a row the single button refuses is left out of the run, not sent and not silently dropped', () => {
  const withBroken = [...queue, edit('a4', 'vendor-a', { optionsProblem: 'incomplete' })];
  const plan = targetsFor(withBroken, selectVendor(withBroken, 'vendor-a'));
  assert.deepEqual(
    plan.targets.map((target) => target.id),
    ['a1', 'a2', 'a3'],
  );
  assert.deepEqual(plan.skipped, ['a4']);
  // the kind travels with the id, because an item edit and a catalog rename are
  // two different functions on the server
  assert.deepEqual(plan.targets[2], { id: 'a3', kind: 'change' });
});

test('every target lands: one call each, in the queue order, nothing left over', async () => {
  const sent: string[] = [];
  const outcome = await runBulkApproval(async (target) => {
    sent.push(target.id);
  }, targetsFor(queue, selectVendor(queue, 'vendor-a')).targets);
  assert.deepEqual(sent, ['a1', 'a2', 'a3']);
  assert.deepEqual(outcome.approved, ['a1', 'a2', 'a3']);
  assert.deepEqual(outcome.failed, []);
});

test('a refusal halfway keeps what landed, keeps going, and counts both', async () => {
  const sent: string[] = [];
  const outcome = await runBulkApproval(async (target) => {
    sent.push(target.id);
    if (target.id === 'a2') {
      const error = new Error('gone') as Error & { code: string };
      error.code = 'gone';
      throw error;
    }
  }, targetsFor(queue, selectVendor(queue, 'vendor-a')).targets);
  // the run does not stop at the refusal: a3 is still attempted
  assert.deepEqual(sent, ['a1', 'a2', 'a3']);
  assert.deepEqual(outcome.approved, ['a1', 'a3']);
  assert.deepEqual(outcome.failed, [{ id: 'a2', code: 'gone' }]);
});

test('a failure with no code is reported as failed rather than crashing the run', async () => {
  const outcome = await runBulkApproval(async () => {
    throw new Error('network');
  }, [{ id: 'a1', kind: 'new' }]);
  assert.deepEqual(outcome.approved, []);
  assert.deepEqual(outcome.failed, [{ id: 'a1', code: 'failed' }]);
});
