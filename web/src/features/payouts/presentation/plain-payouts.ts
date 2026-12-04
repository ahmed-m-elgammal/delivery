// The plain-language layer for the vendor's earnings screen: one sentence for
// what the vendor is owed and why, and a plain line for each section. Pure
// functions, so the wording rules are tested without a browser.
import type { AccountTotals } from '../domain/payouts.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = { money: (piasters: number) => string };

/** What the vendor is owed right now, and what it is made of. */
export function payoutsLead(totals: AccountTotals, f: PlainFormat): Plain {
  if (totals.balancePiasters === 0 && totals.foodPiasters === 0) {
    return { key: 'vendor.plain.payouts.leadZero', vars: {} };
  }
  const vars = {
    balance: f.money(totals.balancePiasters),
    food: f.money(totals.foodPiasters),
    settled: f.money(totals.settledPiasters),
  };
  if (totals.adjustmentPiasters !== 0) {
    return {
      key: 'vendor.plain.payouts.leadWithAdjustments',
      vars: { ...vars, adjustments: f.money(Math.abs(totals.adjustmentPiasters)) },
    };
  }
  return { key: 'vendor.plain.payouts.lead', vars };
}
