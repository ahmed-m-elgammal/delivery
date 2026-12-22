import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { AccountTotals } from '../src/features/payouts/domain/payouts.ts';
import { payoutsLead } from '../src/features/payouts/presentation/plain-payouts.ts';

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

test('the lead says what is owed right now', () => {
  const lead = payoutsLead(
    totals({ foodPiasters: 240_000, settledPiasters: 100_000, balancePiasters: 140_000 }),
    f,
  );
  assert.equal(lead.key, 'vendor.plain.payouts.lead');
  assert.equal(lead.vars.balance, '1400 EGP');
});

test('the lead carries no sum of its own: the breakdown names every part', () => {
  const lead = payoutsLead(
    totals({ foodPiasters: 100_000, refusalPiasters: 20_000, adjustmentPiasters: -20_000, balancePiasters: 100_000 }),
    f,
  );
  assert.deepEqual(Object.keys(lead.vars), ['balance']);
});

test('an account below zero is not "owed -50"', () => {
  const lead = payoutsLead(totals({ adjustmentPiasters: -5_000, balancePiasters: -5_000 }), f);
  assert.equal(lead.key, 'vendor.plain.payouts.leadBelowZero');
  assert.equal(lead.vars.amount, '50 EGP');
});

test('an empty account says nothing is owed yet', () => {
  assert.equal(payoutsLead(totals(), f).key, 'vendor.plain.payouts.leadZero');
});

test('an account paid down to zero still reads as owed zero, not as empty', () => {
  const lead = payoutsLead(totals({ foodPiasters: 10_000, settledPiasters: 10_000 }), f);
  assert.equal(lead.key, 'vendor.plain.payouts.lead');
  assert.equal(lead.vars.balance, '0 EGP');
});
