// Approving a store's queue in one go. The bar and the hook decide nothing:
// they build a list of the same per-item targets the single button sends and run
// them one after another. These tests pin what would make a bulk action a break
// if it were wrong - it never spans two stores, it never sends a row the single
// button would refuse, select-all only takes what is on screen, a run can be
// stopped, and a refusal halfway leaves an honest count.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { PendingEdit } from '../src/features/menu-approvals/domain/approvals.ts';
import {
  progressOf,
  runBulkApproval,
  selectShown,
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
  selected = toggleOne(queue, selected, 'b1');
  assert.deepEqual([...selected], ['a1']);
  selected = toggleOne(queue, selected, 'a1');
  assert.equal(selected.size, 0);
});

test('a row with no store id cannot be ticked at all', () => {
  const withNone = [...queue, edit('n1', '')];
  const selected = toggleOne(withNone, new Set(), 'n1');
  assert.equal(selected.size, 0);
});

test('a selection that spans two stores sends nothing, and says why', () => {
  const mixed = new Set(['a1', 'b1']);
  assert.equal(selectionVendor(queue, mixed), null);
  const plan = targetsFor(queue, mixed);
  assert.deepEqual(plan.targets, []);
  assert.equal(plan.refused, 'twoStores');
});

test('a selection that somehow holds a row with no store id is refused too', () => {
  const withNone = [...queue, edit('n1', '')];
  const plan = targetsFor(withNone, new Set(['a1', 'n1']));
  assert.deepEqual(plan.targets, []);
  assert.equal(plan.refused, 'twoStores');
});

test('select all takes only the rows it is shown, never the store behind a search', () => {
  // the screen is showing one row of vendor-a after a search
  const shownIds = ['a2'];
  const selected = selectShown(shownIds);
  assert.deepEqual([...selected], ['a2']);
  const plan = targetsFor(queue, selected);
  assert.deepEqual(
    plan.targets.map((target) => target.id),
    ['a2'],
  );
});

test('a row the single button refuses is left out of the run and reported as skipped', () => {
  const withBroken = [...queue, edit('a4', 'vendor-a', { optionsProblem: 'incomplete' })];
  const plan = targetsFor(withBroken, new Set(['a1', 'a2', 'a3', 'a4']));
  assert.deepEqual(
    plan.targets.map((target) => target.id),
    ['a1', 'a2', 'a3'],
  );
  assert.deepEqual(plan.skipped, ['a4']);
  assert.equal(plan.refused, null);
  assert.deepEqual(plan.targets[2], { id: 'a3', kind: 'change' });
});

test('every target lands: one call each, in the queue order, nothing left over', async () => {
  const sent: string[] = [];
  const outcome = await runBulkApproval(async (target) => {
    sent.push(target.id);
  }, targetsFor(queue, new Set(['a1', 'a2', 'a3'])).targets);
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
  }, targetsFor(queue, new Set(['a1', 'a2', 'a3'])).targets);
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

test('progress is reported for every decision, so a long run is not a frozen screen', async () => {
  const seen: string[] = [];
  await runBulkApproval(
    async () => {},
    targetsFor(queue, new Set(['a1', 'a2', 'a3'])).targets,
    { onProgress: (done, total) => seen.push(`${done}/${total}`) },
  );
  assert.deepEqual(seen, ['1/3', '2/3', '3/3']);
});

test('a run that refuses every row reports no approvals, not a finished bar', async () => {
  // 1 Jan 2027: 3,700 refusals read as "3,700 of 3,919" on the bar, because the
  // progress counted the calls made. The count a person reads while a run is
  // going has to be the same count the outcome line prints at the end.
  const seen: Array<{ approved: number; failed: number }> = [];
  await runBulkApproval(
    async () => {
      const error = new Error('invalid') as Error & { code: string };
      error.code = 'invalid';
      throw error;
    },
    targetsFor(queue, new Set(['a1', 'a2', 'a3'])).targets,
    { onProgress: (_done, _total, outcome) => seen.push({ approved: outcome.approved.length, failed: outcome.failed.length }) },
  );
  assert.deepEqual(seen, [
    { approved: 0, failed: 1 },
    { approved: 0, failed: 2 },
    { approved: 0, failed: 3 },
  ]);
});

test('the numbers the bar shows are read off the outcome, never off the attempts', async () => {
  // the exact mapping useMenuApprovals calls while a run is going: 3,700 calls
  // and 0 approvals must read as 0, because that is what the server said
  const outcome = await runBulkApproval(async () => {
    const error = new Error('invalid') as Error & { code: string };
    error.code = 'invalid';
    throw error;
  }, [{ id: 'a1', kind: 'new' }, { id: 'a2', kind: 'new' }]);
  assert.deepEqual(progressOf(outcome, 2), { approved: 0, failed: 2, total: 2 });
  const mixed = await runBulkApproval(async (target) => {
    if (target.id === 'a2') throw Object.assign(new Error('invalid'), { code: 'invalid' });
  }, [{ id: 'a1', kind: 'new' }, { id: 'a2', kind: 'new' }]);
  assert.deepEqual(progressOf(mixed, 2), { approved: 1, failed: 1, total: 2 });
});

test('a run that is half refused reports both numbers from the outcome', async () => {
  const seen: Array<{ approved: number; failed: number }> = [];
  const outcome = await runBulkApproval(
    async (target) => {
      if (target.id !== 'a1') {
        const error = new Error('invalid') as Error & { code: string };
        error.code = 'invalid';
        throw error;
      }
    },
    targetsFor(queue, new Set(['a1', 'a2', 'a3'])).targets,
    { onProgress: (_done, _total, running) => seen.push({ approved: running.approved.length, failed: running.failed.length }) },
  );
  assert.deepEqual(seen.at(-1), { approved: 1, failed: 2 });
  assert.equal(outcome.approved.length, 1);
  assert.equal(outcome.failed.length, 2);
});

test('a stop leaves what was already approved approved, and sends nothing more', async () => {
  const sent: string[] = [];
  let stop = false;
  const outcome = await runBulkApproval(
    async (target) => {
      sent.push(target.id);
      stop = true; // asked to stop after the first decision
    },
    targetsFor(queue, new Set(['a1', 'a2', 'a3'])).targets,
    { shouldStop: () => stop },
  );
  assert.deepEqual(sent, ['a1']);
  assert.deepEqual(outcome.approved, ['a1']);
});

test('a stopped run accounts for every row it was given, not just the ones it sent', async () => {
  let stop = false;
  const outcome = await runBulkApproval(
    async () => {
      stop = true;
    },
    targetsFor(queue, new Set(['a1', 'a2', 'a3'])).targets,
    { shouldStop: () => stop },
  );
  // one approved, two never sent: a callout reading "1 approved" alone would be
  // a lie by omission after a cancel
  assert.deepEqual(outcome.approved, ['a1']);
  assert.deepEqual(outcome.notSent, ['a2', 'a3']);
  const accounted = outcome.approved.length + outcome.failed.length + outcome.notSent.length;
  assert.equal(accounted, 3);
});

test('a run that is not stopped leaves nothing unsent', async () => {
  const outcome = await runBulkApproval(async () => {}, targetsFor(queue, new Set(['a1', 'a2', 'a3'])).targets);
  assert.deepEqual(outcome.notSent, []);
});
