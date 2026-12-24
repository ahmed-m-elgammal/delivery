// The one line under the vendor's number. A shopkeeper opens this screen to
// know one thing, so the line answers it and nothing else: when the money
// comes. A below-zero account is the one case where the number is not money he
// is getting, and it says so instead of promising a payout.
import type { AccountTotals } from '../domain/payouts.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = { money: (piasters: number) => string };

export function heroLine(totals: AccountTotals, f: PlainFormat): Plain {
  if (totals.balancePiasters < 0) {
    return {
      key: 'vendor.plain.payouts.belowZero',
      vars: { amount: f.money(Math.abs(totals.balancePiasters)) },
    };
  }
  return { key: 'vendor.plain.payouts.payday', vars: {} };
}
