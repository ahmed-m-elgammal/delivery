// The render harness, proven on a real screen and on one driven transition.
// See tests/harness/README.md for the pattern a screen adopts to get this.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { ScreenState } from '../src/components/ui/stale-state.ts';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { createStore } = await import('./harness/store.ts');
const { SettlementsView } = await import(
  '../src/features/admin-settlements/presentation/components/SettlementsView.tsx'
);
const { AppStaleBanner } = await import('../src/components/ui/AppStaleBanner.tsx');
const { afterFailure } = await import('../src/components/ui/stale-state.ts');
const { arRefresh } = await import('../src/i18n/ar-refresh.ts');
const { enRefresh } = await import('../src/i18n/en-refresh.ts');
const { CustomersView } = await import(
  '../src/features/admin-customers/presentation/components/CustomersView.tsx'
);
const { OpsView } = await import('../src/features/admin-ops/presentation/components/OpsView.tsx');
const { arSettlements } = await import('../src/i18n/ar-settlements.ts');
const { enSettlements } = await import('../src/i18n/en-settlements.ts');
const { arMoney } = await import('../src/i18n/ar-money.ts');
const { enMoney } = await import('../src/i18n/en-money.ts');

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

test('a rider the company owes offers Pay, and the open form asks how the money went', () => {
  // 0103: his cut came out higher than the cash he collected, so the balance is
  // negative and the direction is money out
  const owed = { accountId: 'r9', nameAr: 'مصطفى كامل', nameEn: 'Mostafa Kamel', balancePiasters: -7_500, lastSettledAt: null };
  const closedEn = renderScreen(createElement(SettlementsView, { state: readyState({ accounts: [owed] }) as never }), 'en');
  assert.ok(closedEn.includes(enMoney['admin.settlements.pay']), closedEn);
  assert.ok(!closedEn.includes(enMoney['admin.settlements.open']), closedEn);

  const open = readyState({ accounts: [owed], selected: owed, method: 'cash' });
  for (const [lang, dict] of [
    ['en', { ...enMoney, ...enSettlements }],
    ['ar', { ...arMoney, ...arSettlements }],
  ] as const) {
    const out = renderScreen(createElement(SettlementsView, { state: open as never }), lang);
    // the group's own name is an aria-label, which the text renderer does not
    // print; the two choices it names are what a person sees
    assert.ok(out.includes(dict['admin.settlements.method.cash']), out);
    assert.ok(out.includes(dict['admin.settlements.method.wallet']), out);
    assert.ok(out.includes(dict['admin.settlements.rider.payoutSubmit']), out);
    // the money-in submit and hint never show on a row that is owed
    assert.ok(!out.includes(dict['admin.settlements.rider.submit']), out);
    assert.ok(!out.includes(dict['admin.settlements.rider.hint']), out);
  }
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

test('the stale rule and its banner, driven through a store, in both languages', () => {
  // The adoption recipe: the screen's state lives in a store, the rule that
  // changes it is the product's own, and the assertion is about the words a
  // reader sees. Break `afterFailure` and this goes red.
  const rows = ['Mahmoud Salem', 'Ahmed Fathy'];
  const store = createStore<ScreenState>({ status: 'loading', stale: false });
  const Screen = () => {
    const state = store.get();
    return createElement(
      'div',
      null,
      state.stale ? createElement(AppStaleBanner) : null,
      state.status === 'error' ? createElement('p', null, 'could not load') : null,
      ...rows.map((row) => createElement('p', { key: row }, row)),
    );
  };

  // a first load that fails: the error state, no banner over nothing
  store.set(afterFailure(false, 'failed'));
  const firstLoad = renderScreen(createElement(Screen), 'en');
  assert.match(firstLoad, /could not load/);
  assert.doesNotMatch(firstLoad, /refresh/i);

  // a refresh that fails with rows on screen: the rows stay, the banner says why
  store.set(afterFailure(true, 'failed'));
  const en = renderScreen(createElement(Screen), 'en');
  // the sentence that ships, not a copy of it: a copy change must not red this
  assert.ok(en.includes(enRefresh['common.stale']), en);
  assert.match(en, /Mahmoud Salem/);
  assert.match(en, /Ahmed Fathy/);

  const ar = renderScreen(createElement(Screen), 'ar');
  assert.ok(ar.includes(arRefresh['common.stale']), ar);
  assert.match(ar, /Mahmoud Salem/);

  // a signed-out answer is never "what's below may be old"
  store.set(afterFailure(true, 'notAllowed'));
  const refused = renderScreen(createElement(Screen), 'en');
  assert.doesNotMatch(refused, /refresh/i);
  assert.match(refused, /could not load/);
});

test('a settlements load that was refused says so, in both languages', () => {
  // The words that ship, taken from the dictionaries: a copy change must not red
  // this, but a refusal being reported as a connection problem must.
  const refused = (locale: 'ar' | 'en') =>
    renderScreen(
      createElement(SettlementsView, {
        state: readyState({ status: 'error', accounts: [], outstanding: 0, loadFailure: 'notAllowed' }) as never,
      }),
      locale,
    );

  const ar = refused('ar');
  assert.ok(ar.includes(arSettlements['admin.settlements.error.notAllowed']), ar);
  assert.ok(ar.includes(arSettlements['admin.settlements.error.notAllowedHint']), ar);
  assert.ok(!ar.includes(arMoney['admin.settlements.error.loadHint']), ar);

  const en = refused('en');
  assert.ok(en.includes(enSettlements['admin.settlements.error.notAllowed']), en);
  assert.ok(en.includes(enSettlements['admin.settlements.error.notAllowedHint']), en);
  assert.ok(!en.includes(enMoney['admin.settlements.error.loadHint']), en);
});

test('a settlements load that simply failed keeps the neutral hint, not the refusal line', () => {
  const failed = renderScreen(
    createElement(SettlementsView, {
      state: readyState({ status: 'error', accounts: [], outstanding: 0, loadFailure: 'failed' }) as never,
    }),
    'en',
  );
  assert.ok(failed.includes(enMoney['admin.settlements.error.loadHint']), failed);
  assert.ok(!failed.includes(enSettlements['admin.settlements.error.notAllowed']), failed);
});

test('settlements and ops each carry the refresh, and a first-load error does not', () => {
  const ready = renderScreen(createElement(SettlementsView, { state: readyState() as never }), 'ar');
  assert.ok(ready.includes(arRefresh['common.refresh']), ready);

  const failed = renderScreen(
    createElement(SettlementsView, {
      state: readyState({ status: 'error', accounts: [], outstanding: 0, loadFailure: 'failed' }) as never,
    }),
    'ar',
  );
  assert.ok(!failed.includes(arRefresh['common.refresh']), failed);

  const opsState = {
    mainStatus: 'ready',
    timing: null,
    quality: null,
    refusalStatus: 'loading',
    refusal: null,
    period: '7d',
    group: 'customer',
    failure: null,
    stale: false,
    setPeriod: () => {},
    setGroup: () => {},
    reload: () => {},
  };
  const ops = renderScreen(createElement(OpsView, { state: opsState as never }), 'en');
  assert.ok(ops.includes(enRefresh['common.refresh']), ops);
});
