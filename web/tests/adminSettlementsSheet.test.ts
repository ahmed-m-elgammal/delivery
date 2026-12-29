// The Settle up sheet as an admin reads it before recording a payment: the
// history has to add up to the balance it sits under, and the day it says the
// account was last settled has to be the day of the payment row below it.
// Cairo is two hours ahead of UTC, so a hand-in at 22:30 UTC happened at 00:30
// on the next Cairo day: the one instant that lands two days apart when the
// header and the row are worked out two different ways.
process.env.TZ = 'Africa/Cairo';

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { SettlementsView } = await import(
  '../src/features/admin-settlements/presentation/components/SettlementsView.tsx'
);
type State = import('../src/features/admin-settlements/presentation/useSettlements.ts').SettlementsState;
type Account = import('../src/features/admin-settlements/domain/settlements.ts').SettlementAccount;
type Statement = import('../src/features/admin-settlements/domain/settlements.ts').AccountStatement;

/** 00:30 on 20 Dec in Cairo, still 19 Dec in UTC: the hand-in the audit found
 *  printed as one day in the header and another in the row. */
const HAND_IN = '2026-12-19T22:30:00Z';

const account = (over: Partial<Account> = {}): Account => ({
  accountId: 'r2',
  nameAr: 'محمود سالم',
  nameEn: 'Mahmoud Salem',
  balancePiasters: 48_500,
  lastSettledAt: HAND_IN,
  shift: null,
  ...over,
});

/** Three movements summing to 88 EGP under a balance of 485 EGP, the numbers
 *  the audit read off the live rows: 485 - 88 = 397 to open on. */
const statement = (over: Partial<Statement> = {}): Statement => ({
  balancePiasters: 48_500,
  movementPiasters: null,
  hasMore: false,
  rows: [
    { id: 3, entryType: 'rider_earning', amountPiasters: 1_800, note: '', at: '2026-12-18T09:00:00Z', orderCode: 'MK-1042' },
    { id: 2, entryType: 'cash_collected', amountPiasters: 12_000, note: '', at: '2026-12-17T09:00:00Z', orderCode: 'MK-1041' },
    { id: 1, entryType: 'settlement', amountPiasters: -5_000, note: '', at: HAND_IN, orderCode: null },
  ],
  ...over,
});

function state(over: Partial<State> = {}): State {
  const noop = () => undefined;
  return {
    status: 'ready',
    type: 'rider',
    accounts: [account()],
    outstanding: 48_500,
    selected: account(),
    statement: statement(),
    hasMoreRows: false,
    day: '',
    amount: '',
    note: '',
    method: 'cash',
    amountError: null,
    saving: false,
    error: null,
    loadFailure: null,
    stale: false,
    loadOlderFailed: false,
    justSettled: null,
    shiftSettled: null,
    setType: noop,
    select: noop,
    setAmount: noop,
    setNote: noop,
    setMethod: noop,
    setDay: noop,
    settle: async () => undefined,
    settleShift: async () => undefined,
    loadOlder: async () => undefined,
    reload: noop,
    ...over,
  };
}

const sheet = (over: Partial<State> = {}, locale: 'en' | 'ar' = 'en') =>
  renderScreen(createElement(SettlementsView, { state: state(over) }), locale);

test('the day the sheet says the account was last settled is the day of the payment row under it', () => {
  const text = sheet();
  // the hand-in happened on the 20th in Cairo, which is the day the row shows
  assert.match(text, /Last settled 20 Dec 2026/);
  assert.doesNotMatch(text, /19 Dec 2026/);
  assert.match(text, /20 Dec 2026/);
});

test('the history carries a running balance, and its closing line is the balance', () => {
  const text = sheet();
  // the balance the admin is about to settle against, said again as the last
  // figure of the history: nothing to reconcile against was the finding
  assert.match(text, /Closing balance\s*485 EGP/);
  // each row's balance after it, newest first: the newest row's is the balance
  // itself, then the row before it, then the one before that
  assert.match(text, /467 EGP/);
  assert.match(text, /347 EGP/);
  // and what it opened on: 485 - 88 = 397
  assert.match(text, /Opening balance\s*397 EGP/);
});

test('a day window says what the day did and claims no running balance it cannot anchor', () => {
  const text = sheet({
    day: '2026-12-17',
    statement: statement({
      movementPiasters: 12_000,
      rows: [statement().rows[1]!],
      hasMore: false,
    }),
  });
  assert.match(text, /Day total/);
  // the balance above is all-time; a day's rows are a slice of it, so a closing
  // line here would be a number nothing adds up to
  assert.doesNotMatch(text, /Closing balance/);
  assert.doesNotMatch(text, /Opening balance/);
});

test('the Arabic sheet says the same two things in its own words', () => {
  const text = sheet({}, 'ar');
  // Arabic dates read day-month-year, and both lines are the sheet's own words
  assert.match(text, /آخر تسوية 20-12-2026/);
  assert.match(text, /الرصيد بعد آخر حركة\s*485 جنيه/);
  assert.match(text, /الرصيد قبل أول حركة\s*397 جنيه/);
});
