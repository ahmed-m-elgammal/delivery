// The withdrawals list: what an admin reads on it, in both languages, and the
// one rule that matters - past the promise the row is late, and it says so.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { createElement } = await import('react');
const { WalletWithdrawalsSection } = await import(
  '../src/features/admin-wallet/presentation/components/WalletWithdrawalsSection.tsx'
);
const { isLate, parseWithdrawals, PROMISE_HOURS } = await import(
  '../src/features/admin-wallet/domain/withdrawals.ts'
);

const at = '2026-12-21T13:34:10+02:00';

const row = {
  withdrawalId: 'w1',
  userId: 'u1',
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
    rows: [row],
    failed: false,
    busy: false,
    onSent: async () => true,
    onCancel: async () => true,
    ...over,
  } as Parameters<typeof WalletWithdrawalsSection>[0];
}

const view = (over: Partial<Parameters<typeof WalletWithdrawalsSection>[0]> = {}, locale: 'en' | 'ar' = 'en') =>
  renderScreen(createElement(WalletWithdrawalsSection, section(over)), locale);

test('the list names the customer, what to send, where, and how long he has waited', () => {
  const text = view();
  assert.match(text, /Mona Farid/);
  assert.match(text, /01000025102/);
  assert.match(text, /125 EGP/);
  assert.match(text, /01010073990/);
  assert.match(text, /6 h/);
  assert.match(text, /Mark sent/);
});

test('past 48 hours the row is late, and it says the word, not only the colour', () => {
  const late = view({ rows: [{ ...row, hoursWaiting: 49.2 }] });
  assert.match(late, /49 h/);
  assert.match(late, /late/);
  // and a row inside the promise does not
  assert.doesNotMatch(view(), /late/);
  assert.match(view({ rows: [{ ...row, hoursWaiting: 49.2 }] }, 'ar'), /متأخر/);
});

test('47.6 hours is not drawn as 48: the screen never says late before the server does', () => {
  const text = view({ rows: [{ ...row, hoursWaiting: 47.6 }] });
  assert.match(text, /47 h/);
  assert.doesNotMatch(text, /late/);
});

test('a request minutes old is not drawn as zero hours', () => {
  assert.match(view({ rows: [{ ...row, hoursWaiting: 0.4 }] }), /Under an hour/);
});

test('a failed read says so, and never draws "nothing to send"', () => {
  const text = view({ rows: [], failed: true });
  assert.match(text, /Could not read the withdrawal requests/);
  assert.match(text, /not the same as nobody waiting/);
  assert.doesNotMatch(text, /Nothing to send/);
  assert.match(view({ rows: [], failed: true }, 'ar'), /مش معناه إن مفيش حد مستني/);
});

test('an empty list with a good read says there is nothing to send', () => {
  const text = view({ rows: [], failed: false });
  assert.match(text, /Nothing to send/);
  assert.doesNotMatch(text, /Could not read/);
});

test('a row with no amount keeps its place and says the amount is missing', () => {
  const text = view({ rows: [{ ...row, amountPiasters: null }] });
  assert.match(text, /Mona Farid/);
  assert.match(text, /—/);
});

test('the cancel form is offered with the reason it needs, and the money going back', () => {
  const text = view();
  assert.match(text, /Cannot send/);
  assert.match(view({}, 'ar'), /مش قادر أبعت/);
});

test('the promise is 48 hours and the rule is on the server count', () => {
  assert.equal(PROMISE_HOURS, 48);
  assert.equal(isLate(47.9), false);
  assert.equal(isLate(48), true);
  assert.equal(isLate(null), false);
});

test('the rows are read as the server sends them, and a row with no id is dropped', () => {
  const rows = parseWithdrawals({
    rows: [
      row,
      { ...row, withdrawalId: 'w2', hoursWaiting: 2, requestedAt: at },
      { customerName: 'no id' },
      null,
    ],
  });
  assert.equal(rows.length, 2);
  assert.equal(rows[0].hoursWaiting, 6.4);
  assert.deepEqual(parseWithdrawals(null), []);
  assert.deepEqual(parseWithdrawals({ rows: 'nope' }), []);
});

test('a row the server sent without a status is a request, not a record', () => {
  const rows = parseWithdrawals({ rows: [{ ...row, status: undefined }] });
  assert.equal(rows[0].status, 'requested');
});

test('the section opens on the waiting list, which is the work', () => {
  const text = view();
  assert.match(text, /Mark sent/);
  assert.match(text, /Waiting: 1/);
  assert.doesNotMatch(text, /Sent by/);
});

test('the record says who sent it, when, and to which number', () => {
  const text = view({ view: 'history', history: [sent] });
  assert.match(text, /Hana Sabry/);
  assert.match(text, /20 Dec 2026/);
  assert.match(text, /01010073990/);
  assert.match(text, /125 EGP/);
  assert.match(text, /Dealt with: 1/);
  // and it is a record, not a task
  assert.doesNotMatch(text, /Mark sent/);
  assert.match(view({ view: 'history', history: [sent] }, 'ar'), /بعته مين/);
});

test('a history that could not be read says so, and never reads as an empty record', () => {
  const text = view({ view: 'history', history: [], historyFailed: true });
  assert.match(text, /Could not read what has already been dealt with/);
  assert.match(text, /not the same as nothing having been sent/);
  assert.doesNotMatch(text, /Nothing dealt with yet/);
  // and the waiting list is untouched by it
  assert.match(view({ view: 'waiting', history: [], historyFailed: true }), /Mark sent/);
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
