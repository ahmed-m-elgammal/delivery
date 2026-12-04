import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createSupabaseSettlementsRepository } from '../src/features/admin-settlements/data/settlements-repository.ts';
import { MoneyError } from '../src/features/admin-money/domain/money-error.ts';
import { amountProblem, parseAccount, parseEntry, sortAccounts, totalOutstanding } from '../src/features/admin-settlements/domain/settlements.ts';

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
  assert.deepEqual(calls[1]?.[1], { p_type: 'vendor', p_account: 'v1', p_limit: 20, p_before: 99 });
  error = { message: 'admin_money:exceeds_balance' };
  await assert.rejects(repo.settle('rider', 'r1', 9999999, ''), (e) => e instanceof MoneyError && e.failure === 'exceedsBalance');
});
