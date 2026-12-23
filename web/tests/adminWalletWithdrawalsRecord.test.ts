// The record of what has already been dealt with: what it says about each row,
// what it says while it does not know yet, and what it never claims.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { createElement } = await import('react');
const { WalletWithdrawalsSection } = await import(
  '../src/features/admin-wallet/presentation/components/WalletWithdrawalsSection.tsx'
);
const { parseWithdrawalPage, parseWithdrawals } = await import(
  '../src/features/admin-wallet/domain/withdrawals.ts'
);

const at = '2026-12-21T13:34:10+02:00';

const row = {
  withdrawalId: 'w1',
  customerName: 'Mona Farid',
  customerPhone: '01000025102',
  amountPiasters: 12500,
  destination: '01010073990',
  method: 'vodafone_cash',
  status: 'requested' as const,
  requestedAt: at,
  sentAt: null,
  hoursWaiting: 6.4,
  sentBy: null,
};

/** One that has been dealt with: sent by a named admin, or refused. */
const sent = {
  ...row,
  withdrawalId: 'w9',
  status: 'sent' as const,
  requestedAt: '2026-12-20T07:10:00+02:00',
  sentAt: '2026-12-20T09:10:00+02:00',
  sentBy: 'a1',
  sentByName: 'Hana Sabry',
};

function section(over: Partial<Parameters<typeof WalletWithdrawalsSection>[0]> = {}) {
  return {
    rows: [],
    failed: false,
    busy: false,
    onSent: async () => true,
    onCancel: async () => true,
    view: 'history' as const,
    history: [sent],
    ...over,
  } as Parameters<typeof WalletWithdrawalsSection>[0];
}

const view = (over: Partial<Parameters<typeof WalletWithdrawalsSection>[0]> = {}, locale: 'en' | 'ar' = 'en') =>
  renderScreen(createElement(WalletWithdrawalsSection, section(over)), locale);

test('the record says who sent it, when, and to which number', () => {
  const text = view({ view: 'history', history: [sent] });
  assert.match(text, /Hana Sabry/);
  assert.match(text, /20 Dec 2026/);
  assert.match(text, /01010073990/);
  assert.match(text, /125 EGP/);
  assert.match(text, /The last 1/);
  // and it is a record, not a task
  assert.doesNotMatch(text, /Mark sent/);
  assert.match(view({ view: 'history', history: [sent] }, 'ar'), /مين علّم إنه اتبعت/);
});

test('a history that could not be read says so, and never reads as an empty record', () => {
  const text = view({ view: 'history', history: [], historyFailed: true });
  assert.match(text, /Could not read what has already been dealt with/);
  assert.match(text, /not the same as nothing having been sent/);
  assert.doesNotMatch(text, /Nothing dealt with yet/);
  // and the waiting list is untouched by it
  assert.match(
    view({ view: 'waiting', rows: [row], history: [], historyFailed: true }),
    /Mark sent/,
  );
});

test('a request that was refused reads as not sent, not as sent at an empty time', () => {
  const refused = { ...sent, status: 'cancelled' as const, sentAt: null, sentBy: null, sentByName: null };
  const text = view({ view: 'history', history: [refused] });
  assert.match(text, /Not sent/);
  // and nobody sent it, so it does not blame a name it never asked for
  assert.doesNotMatch(text, /whose name could not be read/);
});

test('the admin id is kept even when no name could be read for it', () => {
  const rows = parseWithdrawals({ rows: [{ ...sent, sentByName: undefined }] });
  assert.equal(rows[0].sentBy, 'a1');
  assert.equal(rows[0].sentByName, undefined);
});

test('while the record is being read it draws a skeleton, not "nothing dealt with yet"', () => {
  const text = view({ view: 'history', history: [], historyLoading: true });
  assert.doesNotMatch(text, /Nothing dealt with yet/);
  assert.doesNotMatch(text, /The last 0/);
  // and once it has answered with nothing, it says so
  assert.match(view({ view: 'history', history: [], historyLoading: false }), /Nothing dealt with yet/);
});

test('the header says what the list is: the last N of M when the server counts them', () => {
  assert.match(view({ view: 'history', history: [sent], historyTotal: 240 }), /The last 1 of 240/);
  // no count from the server yet: it says the last N rather than implying N is all
  const bare = view({ view: 'history', history: [sent], historyTotal: null });
  assert.match(bare, /The last 1/);
  assert.doesNotMatch(bare, /of 240/);
  assert.match(view({ view: 'history', history: [sent], historyTotal: 240 }, 'ar'), /آخر 1 من 240/);
});

test('the record says who marked it sent, not who moved the money', () => {
  assert.match(view({ view: 'history', history: [sent] }), /Marked sent by/);
  assert.match(view({ view: 'history', history: [sent] }, 'ar'), /مين علّم إنه اتبعت/);
});

test('the page total is read when the server sends one, and never invented', () => {
  assert.equal(parseWithdrawalPage({ rows: [row], total: 240 }).total, 240);
  assert.equal(parseWithdrawalPage({ rows: [row] }).total, null);
  assert.equal(parseWithdrawalPage({ rows: [row], total: 'nope' }).total, null);
  // a total below the page it sent is the page, not the smaller number
  assert.equal(parseWithdrawalPage({ rows: [row, { ...row, withdrawalId: 'w2' }], total: 1 }).total, 2);
});
