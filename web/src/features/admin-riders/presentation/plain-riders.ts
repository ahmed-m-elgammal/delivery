// The plain-language layer for the riders list: one sentence for the whole
// list, a plain line under each rider, and who owes money as ranked bars. Pure
// functions, so the wording rules are tested without a browser.
import type { AdminRider } from '../domain/riders.ts';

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

/** How many riders there are, and how many can take deliveries. */
export function ridersLead(counts: RiderCounts, f: PlainFormat): Plain {
  // Nothing to count yet: a sentence of zeroes reads like a shortfall.
  if (counts.all === 0) return { key: 'admin.plain.riders.leadNone', vars: {} };
  const one = (f.plural?.(counts.all) ?? (counts.all === 1 ? 'one' : 'other')) === 'one';
  return {
    key: one ? 'admin.plain.riders.leadOne' : 'admin.plain.riders.lead',
    vars: {
      total: f.count(counts.all),
      approved: f.count(counts.approved),
      requested: f.count(counts.requested),
      stopped: f.count(counts.rejected + counts.revoked),
    },
  };
}

/** One plain line under a rider's name. */
export function riderHintKey(rider: Pick<AdminRider, 'status' | 'isOnline'>): string {
  if (rider.status === 'requested') return 'admin.plain.riders.hint.requested';
  if (rider.status === 'rejected') return 'admin.plain.riders.hint.rejected';
  if (rider.status === 'revoked') return 'admin.plain.riders.hint.revoked';
  if (rider.isOnline) return 'admin.plain.riders.hint.online';
  return 'admin.plain.riders.hint.offline';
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
