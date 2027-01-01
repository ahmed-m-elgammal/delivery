// The line the bar prints while a bulk approve is running.
//
// On 1 Jan 2027 a 3,919-row pharmacy run was refused on every row, and the bar
// read "3,700 of 3,919" while it went: the count was of the calls made, not of
// the approvals the server gave, and Ali read it as 3,700 items live. What a
// person reads to decide whether to wait has to be the same count the outcome
// line prints when the run stops.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { ApprovalsView } = await import('../src/features/menu-approvals/presentation/components/ApprovalsView.tsx');

const row = (id: string, name: string) => ({
  id,
  kind: 'new' as const,
  catalog: null,
  changes: [],
  renameTo: null,
  moveToCategory: null,
  archive: false,
  preparation: null,
  optionsProblem: null,
  vendorId: 'v-pharmacy',
  vendorName: { ar: 'صيدلية ماركتك', en: 'Marketak Pharmacy' },
  name: { ar: name, en: name },
  category: { ar: 'عناية', en: 'Care' },
  variants: [],
  photoKey: null,
  submittedAt: '2027-01-01T12:00:00+02:00',
});

/** Only the fields the screen reads; a run in flight and nothing decided yet. */
function running(progress: { approved: number; failed: number; total: number }) {
  return {
    loading: false,
    edits: [row('a1', 'Shampoo'), row('a2', 'Soap')],
    busyId: null,
    error: null,
    bulkRunning: true,
    bulkOutcome: null,
    bulkProgress: progress,
    approve: async () => {},
    reject: async () => {},
    reload: async () => {},
    approveMany: async () => {},
    cancelBulk: () => {},
    clearBulkOutcome: () => {},
  } as never;
}

test('a run the server is refusing reads "0 of 2 approved", not "2 of 2"', () => {
  const text = renderScreen(createElement(ApprovalsView as never, { state: running({ approved: 0, failed: 2, total: 2 }) }), 'en');
  assert.match(text, /0 of 2 approved/, 'the bar did not report the approvals the server gave');
  assert.match(text, /2 refused so far/, 'the bar did not say the rows were refused');
  assert.doesNotMatch(text, /2 of 2 approved/, 'the bar counted attempts as approvals');
});

test('a run that has decided nothing yet says zero approved and does not mention refusals', () => {
  const text = renderScreen(createElement(ApprovalsView as never, { state: running({ approved: 0, failed: 0, total: 2 }) }), 'en');
  assert.match(text, /0 of 2 approved/);
  assert.doesNotMatch(text, /refused so far/);
});

test('the Arabic line carries the same two numbers, so neither language can drift', () => {
  const text = renderScreen(createElement(ApprovalsView as never, { state: running({ approved: 1, failed: 1, total: 2 }) }), 'ar');
  assert.match(text, /اتوافق على 1 من 2/);
  assert.match(text, /مااتوافقش على 1/);
});
