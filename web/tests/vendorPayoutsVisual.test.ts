import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { AccountTotals } from '../src/features/payouts/domain/payouts.ts';
import { heroLine } from '../src/features/payouts/presentation/plain-payouts.ts';

const f = { money: (piasters: number) => `${Math.round(piasters / 100)} EGP` };

function totals(over: Partial<AccountTotals> = {}): AccountTotals {
  return {
    foodPiasters: 0,
    refusalPiasters: 0,
    adjustmentPiasters: 0,
    settledPiasters: 0,
    balancePiasters: 0,
    ...over,
  };
}

test('the line under the number says when the money comes', () => {
  const line = heroLine(totals({ foodPiasters: 240_000, balancePiasters: 140_000 }), f);
  assert.equal(line.key, 'vendor.plain.payouts.payday');
  assert.deepEqual(line.vars, {});
});

test('nothing owed still promises nothing: the line is the same one', () => {
  assert.equal(heroLine(totals(), f).key, 'vendor.plain.payouts.payday');
});

test('an account below zero says so instead of promising a payout', () => {
  const line = heroLine(totals({ adjustmentPiasters: -5_000, balancePiasters: -5_000 }), f);
  assert.equal(line.key, 'vendor.plain.payouts.belowZero');
  assert.equal(line.vars.amount, '50 EGP');
});
