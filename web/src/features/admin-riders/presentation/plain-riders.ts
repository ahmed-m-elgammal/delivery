// The plain-language layer for the riders list: one sentence for the whole
// list, a plain line under each rider, and who owes money as ranked bars. Pure
// functions, so the wording rules are tested without a browser.
import type { AdminRider, RiderDecision, RiderStatus } from '../domain/riders.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = {
  count: (value: number) => string;
  /** The locale's plural category for a count; English needs it for "1 rider". */
  plural?: (value: number) => string;
};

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

/** How many riders there are, and how many can take deliveries. */
export function ridersLead(counts: RiderCounts, f: PlainFormat): Plain {
  // Nothing to count yet: a sentence of zeroes reads like a shortfall.
  if (counts.all === 0) return { key: 'admin.plain.riders.leadNone', vars: {} };
  // The lead states how many riders the page holds and stops there. The tiles
  // carry approved, waiting and stopped, so repeating them here was the same
  // duplication this card was meant to remove, in prose instead of a tile.
  const category = f.plural?.(counts.all) ?? (counts.all === 1 ? 'one' : 'other');
  return { key: `admin.plain.riders.lead.${category}`, vars: { total: f.count(counts.all) } };
}

/** One plain line under a rider's name. */
export function riderHintKey(rider: Pick<AdminRider, 'status' | 'isOnline'>): string {
  if (rider.status === 'requested') return 'admin.plain.riders.hint.requested';
  if (rider.status === 'rejected') return 'admin.plain.riders.hint.rejected';
  if (rider.status === 'revoked') return 'admin.plain.riders.hint.revoked';
  if (rider.isOnline) return 'admin.plain.riders.hint.online';
  return 'admin.plain.riders.hint.offline';
}

/**
 * What each decision button says. Approving a rejected or a revoked row is not
 * a decision on a request: it puts driver mode back for someone who lost it, so
 * it says so instead of borrowing the queue's word for it.
 */
export function riderDecisionLabelKey(status: RiderStatus, decision: RiderDecision): string {
  if (decision === 'approve' && status !== 'requested') return 'admin.riders.decision.restore';
  return `admin.riders.decision.${decision}`;
}

/**
 * The request a decision is taken on, sent to the server so a click on a stale
 * list is refused instead of applied to a request the applicant has since
 * cancelled and asked again. Only a waiting request has one: a revoke or a
 * restore acts on the row itself.
 */
export function riderDecisionVersion(status: RiderStatus, requestedAt?: string | null): string | null {
  if (status !== 'requested') return null;
  return requestedAt && requestedAt.trim() ? requestedAt : null;
}

/** The riders on this list who still owe money, largest first. */
export function ridersOwing(
  riders: AdminRider[],
  nameOf: (rider: AdminRider) => string,
  limit = 6,
): { id: string; label: string; value: number }[] {
  return [...riders]
    .filter((rider) => rider.owesPiasters > 0)
    .sort((a, b) => b.owesPiasters - a.owesPiasters)
    .slice(0, limit)
    .map((rider) => ({ id: rider.userId, label: nameOf(rider), value: rider.owesPiasters }));
}
