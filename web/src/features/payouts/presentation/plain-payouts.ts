// The plain-language layer for the vendor's earnings screen: one sentence for
// what the vendor is owed and why, and a plain line for each section. Pure
// functions, so the wording rules are tested without a browser.
import type { AccountTotals } from '../domain/payouts.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = { money: (piasters: number) => string };

/** What the vendor is owed right now. The parts are named in the breakdown under
 *  it, each with its own signed figure, so this sentence never has to carry a
 *  sum the reader would have to trust. */
export function payoutsLead(totals: AccountTotals, f: PlainFormat): Plain {
  // below zero is not "owed to you -50": it is an account that needs a person
  if (totals.balancePiasters < 0) {
    return {
      key: 'vendor.plain.payouts.leadBelowZero',
      vars: { amount: f.money(Math.abs(totals.balancePiasters)) },
    };
  }
  if (totals.balancePiasters === 0 && totals.foodPiasters === 0 && totals.refusalPiasters === 0) {
    return { key: 'vendor.plain.payouts.leadZero', vars: {} };
  }
  return { key: 'vendor.plain.payouts.lead', vars: { balance: f.money(totals.balancePiasters) } };
}
