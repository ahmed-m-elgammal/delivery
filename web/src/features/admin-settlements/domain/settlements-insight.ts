// What the settlement screen says in plain words. Pure functions over the
// accounts it already has; the server stays the only place a balance is made.
import type { SettlementAccount } from './settlements.ts';

/** Accounts that still have something to settle, largest first. */
export function owing(accounts: SettlementAccount[]): SettlementAccount[] {
  return accounts
    .filter((account) => account.balancePiasters > 0)
    .sort((a, b) => b.balancePiasters - a.balancePiasters || a.nameEn.localeCompare(b.nameEn));
}

/** The account with the largest balance, or null when nobody owes anything. */
export function largest(accounts: SettlementAccount[]): SettlementAccount | null {
  return owing(accounts)[0] ?? null;
}
