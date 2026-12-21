// The plain-language layer for the riders list: a plain line under each rider,
// and who owes money as ranked bars. Pure functions, so the wording rules are
// tested without a browser.
import type { SettlementAccount } from '../../admin-settlements/domain/settlements.ts';
import type { AdminRider, RiderDecision } from '../domain/riders.ts';

export type RiderCounts = {
  all: number;
  requested: number;
  approved: number;
  rejected: number;
  revoked: number;
};

/** Rejected and revoked both mean the rider is not riding. */
export function stoppedRiders(counts: RiderCounts): number {
  return counts.rejected + counts.revoked;
}

/** One plain line under a rider's name. */
export function riderHintKey(rider: Pick<AdminRider, 'status' | 'isOnline'>): string {
  if (rider.status === 'requested') return 'admin.plain.riders.hint.requested';
  if (rider.status === 'rejected') return 'admin.plain.riders.hint.rejected';
  if (rider.status === 'revoked') return 'admin.plain.riders.hint.revoked';
  if (rider.isOnline) return 'admin.plain.riders.hint.online';
  return 'admin.plain.riders.hint.offline';
}

/** What each decision button says, in the row it sits on. */
export function riderDecisionLabelKey(decision: RiderDecision): string {
  return `admin.riders.decision.${decision}`;
}

/**
 * The state a decision is taken on: `user_roles.decision_revision`, sent back
 * with every decision so a click on a stale list is refused instead of applied
 * to a row that was decided on another screen. The revision moves on every
 * transition, so an old restore or revoke cannot match the row again once it is
 * back in an eligible status. Every decision needs one, so a row that arrived
 * without it fails closed rather than sending null.
 */
export function riderDecisionToken(revision?: string | null): string | null {
  return revision && revision.trim() ? revision.trim() : null;
}

/**
 * Each rider's cash, taken from the settlement accounts rather than from a
 * second sum of our own. Those accounts are the rows the cash screen lists and
 * settles, so the two screens cannot print two different totals for the same
 * money: the figure here is the figure there, for the same person.
 *
 * A rider with no settlement account holds none of Marketak's cash (a rider
 * tied to a vendor takes only that vendor's orders), so a missing row is zero
 * and never a leftover figure from another source.
 */
export function applyCashBalances(riders: AdminRider[], accounts: SettlementAccount[]): AdminRider[] {
  const byAccount = new Map(accounts.map((account) => [account.accountId, account.balancePiasters]));
  return riders.map((rider) => ({ ...rider, owesPiasters: byAccount.get(rider.userId) ?? 0 }));
}

/**
 * Who owes money, largest first, straight from the settlement accounts: the
 * same rows the total above them adds up, including an account whose holder has
 * no row in the queue below (their cash is still Marketak's cash, and hiding it
 * was how a rider could owe money and never be named on this screen).
 */
export function accountsOwing(
  accounts: SettlementAccount[],
  nameOf: (account: SettlementAccount) => string,
  limit = 6,
): { id: string; label: string; value: number }[] {
  return [...accounts]
    .filter((account) => account.balancePiasters > 0)
    .sort((a, b) => b.balancePiasters - a.balancePiasters)
    .slice(0, limit)
    .map((account) => ({ id: account.accountId, label: nameOf(account), value: account.balancePiasters }));
}
