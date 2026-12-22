import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createSupabasePayoutsRepository, demoPayoutsRepository } from '../src/features/payouts/data/payouts-repository.ts';
import { appendPage, parsePayouts } from '../src/features/payouts/domain/payouts.ts';

const BODY = {
  food: '8000', refusals: '650', adjustments: '-500', settled: '2000', balance: '6150',
  last_settlement: { at: '2026-12-03T10:00:00Z', amount: 2000 },
  rows: [
    { id: 9, entry_type: 'settlement', amount: '-2000', note: null, created_at: '2026-12-03T10:00:00Z', order_code: null },
    { id: 8, entry_type: 'adjustment', amount: '-500', note: 'refused', created_at: '2026-12-02T10:00:00Z', order_code: 'MK-1' },
    { id: 7, entry_type: 'refusal_food_due', amount: '650', created_at: '2026-12-01T12:00:00Z', note: null, order_code: 'MK-REF' },
    { id: 6, entry_type: 'vendor_food_due', amount: '8000', created_at: '2026-12-01T10:00:00Z', note: null, order_code: 'MK-ABC123' },
  ],
};

test('the page splits the ledger into statement, adjustments and settlements', () => {
  const page = parsePayouts(BODY);
  assert.deepEqual(page.totals, {
    foodPiasters: 8000,
    refusalPiasters: 650,
    adjustmentPiasters: -500,
    settledPiasters: 2000,
    balancePiasters: 6150,
  });
  assert.deepEqual(page.rows.map((r) => [r.orderCode, r.foodPiasters, r.at]), [
    ['MK-REF', 650, '2026-12-01'],
    ['MK-ABC123', 8000, '2026-12-01'],
  ]);
  assert.equal(page.adjustments[0]?.note, 'refused');
  assert.equal(page.settlements[0]?.amountPiasters, 2000);
  assert.equal(page.cursor, 6);
  assert.equal(page.entryCount, 4);
});

test('refused food is its own line, and its row says so', () => {
  const page = parsePayouts(BODY);
  const refused = page.rows.filter((row) => row.refused);
  assert.deepEqual(refused.map((row) => row.orderCode), ['MK-REF']);
  assert.equal(page.totals.refusalPiasters, 650);
  // the food total is the delivered orders only: a refusal is never counted twice
  assert.equal(page.totals.foodPiasters, 8000);
});

test('a payout reads as money he received, not as a charge', () => {
  const page = parsePayouts(BODY);
  assert.equal(page.settlements[0]?.amountPiasters, 2000);
  assert.equal(page.lastSettlement?.amountPiasters, 2000);
  assert.equal(page.lastSettlement?.settledAt, '2026-12-03');
});

test('totals add up: food plus refused food plus adjustments minus settled is the balance', () => {
  const { totals } = parsePayouts(BODY);
  assert.equal(
    totals.foodPiasters + totals.refusalPiasters + totals.adjustmentPiasters - totals.settledPiasters,
    totals.balancePiasters,
  );
});

test('an empty body is an account with nothing on it and no payout', () => {
  const page = parsePayouts({});
  assert.equal(page.totals.balancePiasters, 0);
  assert.equal(page.totals.refusalPiasters, 0);
  assert.equal(page.lastSettlement, null);
  assert.equal(page.cursor, null);
});

test('the last payout survives a page that holds only orders', () => {
  // the case that used to read "No payout has gone out yet": the newest page is
  // full of orders and the payout sits below it
  const page = parsePayouts({
    food: '3000', balance: '3000',
    last_settlement: { at: '2026-12-04T21:00:00Z', amount: 7500 },
    rows: [{ id: 12, entry_type: 'vendor_food_due', amount: 3000, created_at: '2026-12-05T09:00:00Z', note: null, order_code: 'MK-NEW' }],
  });
  assert.deepEqual(page.settlements, []);
  assert.equal(page.lastSettlement?.amountPiasters, 7500);
  assert.equal(page.lastSettlement?.settledAt, '2026-12-04');
});

test('an older page is appended, the newest totals stay', () => {
  const first = parsePayouts(BODY);
  const older = parsePayouts({ food: '1', rows: [{ id: 3, entry_type: 'vendor_food_due', amount: 100, created_at: '2026-11-30T00:00:00Z', note: null, order_code: 'MK-OLD' }] });
  const joined = appendPage(first, older);
  assert.equal(joined.rows.length, 3);
  assert.equal(joined.totals.balancePiasters, 6150);
  assert.equal(joined.lastSettlement?.amountPiasters, 2000);
  assert.equal(joined.cursor, 3);
});

test('the demo week carries no note, so the Arabic screen has no English in it', async () => {
  // a note is the admin's own words: the demo keeps them empty so the screen
  // shows the translated fallback in both languages
  const page = await demoPayoutsRepository.read('v1', null);
  assert.deepEqual(page.adjustments.map((adjustment) => adjustment.note), ['']);
});

test('the repository asks for the vendor and the page after a ledger id', async () => {
  const calls: unknown[] = [];
  const client = { rpc: async (name: string, args: unknown) => { calls.push([name, args]); return { data: BODY, error: null }; } } as unknown as SupabaseClient;
  const page = await createSupabasePayoutsRepository(client).read('v1', 50);
  assert.deepEqual(calls[0], ['vendor_payouts', { p_vendor: 'v1', p_limit: 20, p_before: 50 }]);
  assert.equal(page.totals.balancePiasters, 6150);
});
