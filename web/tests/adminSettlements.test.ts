import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createSupabaseSettlementsRepository } from '../src/features/admin-settlements/data/settlements-repository.ts';
import { MoneyError } from '../src/features/admin-money/domain/money-error.ts';
import { amountProblem, parseAccount, parseEntry, parseShift, settleDirectionFor, shiftDirection, sortAccounts, totalOutstanding } from '../src/features/admin-settlements/domain/settlements.ts';

const account = (id: string, en: string, balance: number) =>
  parseAccount({ account_id: id, name: { en, ar: en }, balance, last_settled_at: null });

test('balances come back as whole piasters, bigint strings included', () => {
  assert.equal(parseAccount({ account_id: 'a', name: null, balance: '12345', last_settled_at: null }).balancePiasters, 12345);
  assert.equal(parseEntry({ id: '7', entry_type: 'settlement', amount: '-5000', note: ' x ', created_at: 't', order_code: null }).amountPiasters, -5000);
});

test('accounts with money to settle come first, outstanding ignores credits', () => {
  const list = sortAccounts([account('a', 'Zed', 0), account('b', 'Amr', 5000), account('c', 'Bob', -200), account('d', 'Ann', 5000)]);
  assert.deepEqual(list.map((a) => a.accountId), ['b', 'd', 'a', 'c']);
  assert.equal(totalOutstanding(list), 10000);
});

test('an amount can be neither invalid nor above the balance', () => {
  assert.equal(amountProblem(null, 100), 'invalid');
  assert.equal(amountProblem(101, 100), 'exceeds');
  assert.equal(amountProblem(100, 100), null);
  // the balance's sign says which way it settles, so its size is the ceiling
  // in both directions: a payout can never be more than what is owed
  assert.equal(amountProblem(2001, -2000), 'exceeds');
  assert.equal(amountProblem(2000, -2000), null);
});

test('the sign of the balance picks the direction, and a vendor below zero has none', () => {
  assert.equal(settleDirectionFor('rider', 5000), 'in');
  assert.equal(settleDirectionFor('rider', -2000), 'out');
  assert.equal(settleDirectionFor('rider', 0), null);
  assert.equal(settleDirectionFor('vendor', 5000), 'in');
  // an overpaid vendor is not something an admin action can take back
  assert.equal(settleDirectionFor('vendor', -2000), null);
});

test('settle sends integer piasters and a typed failure comes back', async () => {
  const calls: [string, Record<string, unknown>][] = [];
  let error: { message: string } | null = null;
  const client = {
    rpc: async (name: string, args: Record<string, unknown>) => {
      calls.push([name, args]);
      return { data: name === 'admin_ledger_statement' ? { balance: '3500', rows: [] } : [], error };
    },
  } as unknown as SupabaseClient;
  const repo = createSupabaseSettlementsRepository(client);
  await repo.settle('rider', 'r1', 5000, '');
  assert.deepEqual(calls[0], ['admin_settle', { p_type: 'rider', p_account: 'r1', p_amount: 5000, p_note: null }]);
  const page = await repo.statement('vendor', 'v1', 20, 99);
  assert.equal(page.balancePiasters, 3500);
  // 0140: the statement call carries the window, null when none is set
  assert.deepEqual(calls[1]?.[1], {
    p_type: 'vendor', p_account: 'v1', p_limit: 20, p_before: 99, p_from: null, p_to: null,
  });
  error = { message: 'admin_money:exceeds_balance' };
  await assert.rejects(repo.settle('rider', 'r1', 9999999, ''), (e) => e instanceof MoneyError && e.failure === 'exceedsBalance');
});

test('a payout sends the account, the amount and the method, and its two refusals are typed', async () => {
  const calls: [string, Record<string, unknown>][] = [];
  let error: { message: string } | null = null;
  const client = {
    rpc: async (name: string, args: Record<string, unknown>) => {
      calls.push([name, args]);
      return { data: [], error };
    },
  } as unknown as SupabaseClient;
  const repo = createSupabaseSettlementsRepository(client);
  await repo.payout('r1', 2000, 'wallet', '');
  assert.deepEqual(calls[0], ['admin_payout', { p_account: 'r1', p_amount: 2000, p_method: 'wallet', p_note: null }]);
  // the two refusals this button exists to explain get their own lines, not the
  // generic failed one
  for (const [code, failure] of [
    ['nothing_owed', 'nothingOwed'],
    ['invalid_method', 'invalidMethod'],
  ] as const) {
    error = { message: `admin_money:${code}` };
    await assert.rejects(repo.payout('r1', 2000, 'cash', ''), (e) => e instanceof MoneyError && e.failure === failure);
  }
});

test('a rider row carries his open shift, and a row without one is null', () => {
  const withShift = parseAccount({
    account_id: 'r1',
    name: { en: 'Mahmoud' },
    balance: 18000,
    last_settled_at: null,
    shift: {
      id: 's1',
      started_at: '2026-12-23T07:00:00Z',
      ended_at: '2026-12-23T15:40:00Z',
      orders: '4',
      collected: '20000',
      earned: '5000',
      net: '15000',
    },
  });
  assert.deepEqual(withShift.shift, {
    id: 's1',
    startedAt: '2026-12-23T07:00:00Z',
    endedAt: '2026-12-23T15:40:00Z',
    orders: 4,
    collectedPiasters: 20000,
    earnedPiasters: 5000,
    netPiasters: 15000,
  });
  // not on shift is an answer, not zeroes: the row draws no shift line
  assert.equal(parseAccount({ account_id: 'r2', name: null, balance: 0, last_settled_at: null }).shift, null);
  assert.equal(parseShift(null), null);
});

test('a shift settles whichever way its own net points', () => {
  const shift = (net: number) => ({ id: 's', startedAt: 't', endedAt: 'u', orders: 1, collectedPiasters: 0, earnedPiasters: 0, netPiasters: net });
  assert.equal(shiftDirection(shift(15000)), 'in');
  assert.equal(shiftDirection(shift(-5000)), 'out');
  // a period that came to nothing has nothing to record
  assert.equal(shiftDirection(shift(0)), null);
});

test('settling a shift names the shift, never a figure, and reads back the direction', async () => {
  const calls: [string, Record<string, unknown>][] = [];
  let error: { message: string } | null = null;
  const client = {
    rpc: async (name: string, args: Record<string, unknown>) => {
      calls.push([name, args]);
      return { data: { settlement_id: 'st1', direction: 'out', amount: '5000' }, error };
    },
  } as unknown as SupabaseClient;
  const repo = createSupabaseSettlementsRepository(client);
  const done = await repo.settleShift('s1', 'wallet', '');
  assert.deepEqual(calls[0], ['admin_settle_shift', { p_shift: 's1', p_method: 'wallet', p_note: null }]);
  assert.deepEqual(done, { settlementId: 'st1', direction: 'out', amountPiasters: 5000 });
  // 0237's three refusals get their own lines instead of the generic one
  for (const [code, failure] of [
    ['shift_open', 'shiftOpen'],
    ['shift_settled', 'shiftSettled'],
    ['nothing_to_settle', 'nothingToSettle'],
  ] as const) {
    error = { message: `admin_money:${code}` };
    await assert.rejects(repo.settleShift('s1', 'cash', ''), (e) => e instanceof MoneyError && e.failure === failure);
  }
});
