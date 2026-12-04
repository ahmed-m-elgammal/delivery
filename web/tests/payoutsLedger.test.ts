import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createSupabasePayoutsRepository } from '../src/features/payouts/data/payouts-repository.ts';
import { appendPage, parsePayouts } from '../src/features/payouts/domain/payouts.ts';

const BODY = {
  food: '8000', adjustments: '-500', settled: '2000', balance: '5500',
  rows: [
    { id: 9, entry_type: 'settlement', amount: '-2000', note: null, created_at: '2026-12-03T10:00:00Z', order_code: null },
    { id: 8, entry_type: 'adjustment', amount: '-500', note: 'refused', created_at: '2026-12-02T10:00:00Z', order_code: 'MK-1' },
    { id: 7, entry_type: 'vendor_food_due', amount: '8000', created_at: '2026-12-01T10:00:00Z', note: null, order_code: 'MK-ABC123' },
  ],
};

test('the page splits the ledger into statement, adjustments and settlements', () => {
  const page = parsePayouts(BODY);
  assert.deepEqual(page.totals, { foodPiasters: 8000, adjustmentPiasters: -500, settledPiasters: 2000, balancePiasters: 5500 });
  assert.deepEqual(page.rows.map((r) => [r.orderCode, r.foodPiasters, r.at]), [['MK-ABC123', 8000, '2026-12-01']]);
  assert.equal(page.adjustments[0]?.note, 'refused');
  assert.equal(page.settlements[0]?.amountPiasters, 2000);
  assert.equal(page.cursor, 7);
  assert.equal(page.entryCount, 3);
});

test('totals add up: food plus adjustments minus settled is the balance', () => {
  const { totals } = parsePayouts(BODY);
  assert.equal(totals.foodPiasters + totals.adjustmentPiasters - totals.settledPiasters, totals.balancePiasters);
});

test('an empty body is an account with nothing on it', () => {
  const page = parsePayouts({});
  assert.equal(page.totals.balancePiasters, 0);
  assert.equal(page.cursor, null);
});

test('an older page is appended, the newest totals stay', () => {
  const first = parsePayouts(BODY);
  const older = parsePayouts({ food: '1', rows: [{ id: 3, entry_type: 'vendor_food_due', amount: 100, created_at: '2026-11-30T00:00:00Z', note: null, order_code: 'MK-OLD' }] });
  const joined = appendPage(first, older);
  assert.equal(joined.rows.length, 2);
  assert.equal(joined.totals.balancePiasters, 5500);
  assert.equal(joined.cursor, 3);
});

test('the repository asks for the vendor and the page after a ledger id', async () => {
  const calls: unknown[] = [];
  const client = { rpc: async (name: string, args: unknown) => { calls.push([name, args]); return { data: BODY, error: null }; } } as unknown as SupabaseClient;
  const page = await createSupabasePayoutsRepository(client).read('v1', 50);
  assert.deepEqual(calls[0], ['vendor_payouts', { p_vendor: 'v1', p_limit: 20, p_before: 50 }]);
  assert.equal(page.totals.balancePiasters, 5500);
});
