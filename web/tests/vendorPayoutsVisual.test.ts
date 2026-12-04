import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { AccountTotals } from '../src/features/payouts/domain/payouts.ts';
import { payoutsLead } from '../src/features/payouts/presentation/plain-payouts.ts';

const f = { money: (piasters: number) => `${Math.round(piasters / 100)} EGP` };

function totals(over: Partial<AccountTotals> = {}): AccountTotals {
  return {
    foodPiasters: 0,
    adjustmentPiasters: 0,
    settledPiasters: 0,
    balancePiasters: 0,
    ...over,
  };
}

test('the lead says what is owed and how it was worked out', () => {
  const lead = payoutsLead(
    totals({ foodPiasters: 240_000, settledPiasters: 100_000, balancePiasters: 140_000 }),
    f,
  );
  assert.equal(lead.key, 'vendor.plain.payouts.lead');
  assert.equal(lead.vars.balance, '1400 EGP');
  assert.equal(lead.vars.food, '2400 EGP');
  assert.equal(lead.vars.settled, '1000 EGP');
});

test('a correction is named as its own line', () => {
  const lead = payoutsLead(
    totals({ foodPiasters: 100_000, adjustmentPiasters: -20_000, balancePiasters: 80_000 }),
    f,
  );
  assert.equal(lead.key, 'vendor.plain.payouts.leadWithAdjustments');
  assert.equal(lead.vars.adjustments, '200 EGP');
});

test('an empty account says nothing is owed yet', () => {
  assert.equal(payoutsLead(totals(), f).key, 'vendor.plain.payouts.leadZero');
});
