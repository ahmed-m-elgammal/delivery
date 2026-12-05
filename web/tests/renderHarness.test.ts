// The render harness, proven on a real screen and on one driven transition.
// See tests/harness/README.md for the pattern a screen adopts to get this.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { createStore } = await import('./harness/store.ts');
const { SettlementsView } = await import(
  '../src/features/admin-settlements/presentation/components/SettlementsView.tsx'
);
const { Button } = await import('../src/components/ui/Button.tsx');
const { CustomersView } = await import(
  '../src/features/admin-customers/presentation/components/CustomersView.tsx'
);

/** The settlements screen at rest, ready with two accounts owing cash. */
function readyState(over: Record<string, unknown> = {}) {
  return {
    status: 'ready',
    type: 'rider',
    outstanding: 69_500,
    accounts: [
      { accountId: 'r1', nameAr: 'محمود سالم', nameEn: 'Mahmoud Salem', balancePiasters: 48_500, lastSettledAt: null },
      { accountId: 'r2', nameAr: 'أحمد فتحي', nameEn: 'Ahmed Fathy', balancePiasters: 21_000, lastSettledAt: null },
    ],
    selected: null,
    statement: null,
    hasMoreRows: false,
    amount: '',
    note: '',
    amountError: null,
    saving: false,
    error: null,
    justSettled: null,
    setType: () => {},
    select: () => {},
    setAmount: () => {},
    setNote: () => {},
    settle: async () => {},
    loadOlder: async () => {},
    reload: () => {},
    ...over,
  };
}

test('the settlements screen shows each account and its balance, in the language asked for', () => {
  const en = renderScreen(createElement(SettlementsView, { state: readyState() as never }), 'en');
  assert.match(en, /Mahmoud Salem/);
  assert.match(en, /485 EGP/);
  assert.match(en, /Ahmed Fathy/);

  const ar = renderScreen(createElement(SettlementsView, { state: readyState() as never }), 'ar');
  assert.match(ar, /محمود سالم/);
  assert.match(ar, /485 جنيه/);
  assert.doesNotMatch(ar, /Mahmoud Salem/);
});

test('the same screen with no accounts shows the empty state instead of a list', () => {
  const empty = renderScreen(
    createElement(SettlementsView, { state: readyState({ accounts: [], outstanding: 0 }) as never }),
    'en',
  );
  assert.doesNotMatch(empty, /Mahmoud Salem/);
  assert.match(empty, /No riders yet/);
});

test('the harness renders a second screen without changes: customers, in both languages', () => {
  const customer = {
    id: 'c1',
    name: 'Mona Hassan',
    email: 'mona@example.test',
    phone: '01000000000',
    orders: 12,
    delivered: 10,
    lost: 1,
    open: 1,
    lastOrderAt: '2026-12-01T10:00:00.000Z',
    refusals: 3,
    refusalsTotal: 3,
    lastRefusalAt: '2026-12-02T10:00:00.000Z',
    flagged: true,
    isBlocked: false,
  };
  const state = {
    status: 'ready',
    page: { flagAt: 2, windowDays: 90, total: 1, limit: 25, offset: 0, rows: [customer] },
    draft: '',
    search: '',
    flaggedOnly: false,
    setDraft: () => {},
    submitSearch: () => {},
    setFlaggedOnly: () => {},
    next: () => {},
    previous: () => {},
    reload: () => {},
  };
  const en = renderScreen(createElement(CustomersView, { state: state as never }), 'en');
  assert.match(en, /Mona Hassan/);
  const ar = renderScreen(createElement(CustomersView, { state: state as never }), 'ar');
  assert.match(ar, /Mona Hassan/);
});

test('a control follows the data it kept when a switch fails, and moves when the retry works', () => {
  // The shape every screen should adopt: the filter the rows were fetched with
  // lives in a store beside the rows, so a failed switch can put the control
  // back on it and a test can assert the words a reader would see.
  type State = { shown: string; stale: boolean };
  const store = createStore<State>({ shown: 'riders', stale: false });
  const Chip = () => {
    const state = store.get();
    return createElement(
      'p',
      null,
      createElement(Button, { variant: 'quiet', children: state.shown }),
      state.stale ? createElement('span', null, 'stale') : null,
    );
  };

  const atRest = renderScreen(createElement(Chip), 'en');
  assert.match(atRest, /riders/);
  assert.doesNotMatch(atRest, /stale/);

  // the admin asks for vendors, the read fails: the rows stay, the chip goes back
  store.set({ shown: 'riders', stale: true });
  const afterFailure = renderScreen(createElement(Chip), 'en');
  assert.match(afterFailure, /riders/);
  assert.doesNotMatch(afterFailure, /vendors/);
  assert.match(afterFailure, /stale/);

  // the retry works: the chip follows the data that arrived
  store.set({ shown: 'vendors', stale: false });
  const afterRetry = renderScreen(createElement(Chip), 'en');
  assert.match(afterRetry, /vendors/);
  assert.doesNotMatch(afterRetry, /stale/);
});
