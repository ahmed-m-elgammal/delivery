// The branch's offers: the codes a vendor runs, how much each takes off, when it
// runs, and where it stands with Marketak's approval.
//
// A vendor promo does not go live on the vendor's word: rules-v1 2.1 and 13.4
// and tasks 4.8 all require approval, so the status below carries the whole
// path from draft to live (schema-v1 promos: status, approved_by, starts_at,
// expires_at). The fixture is what the review build reads until the promo API
// is wired.

export type PromoKind = 'percent' | 'fixed' | 'delivery';

export type PromoStatus = 'draft' | 'pending' | 'active' | 'rejected' | 'expired';

export interface Promo {
  id: string;
  /** The code a customer types, kept in Latin letters like the menu prints it. */
  code: string;
  kind: PromoKind;
  /** Percent when kind is 'percent', piasters when 'fixed' or 'delivery'. */
  value: number;
  /** Smallest order the code applies to, in piasters. Zero means no minimum. */
  minOrderPiasters: number;
  status: PromoStatus;
  /** Who approved it, or null while nobody has. */
  approvedBy: string | null;
  /** First day the code works, as an ISO day. */
  startsAt: string;
  /** Last day the code works, or null when it runs until stopped. */
  expiresAt: string | null;
  /** How many orders used the code so far. */
  redemptions: number;
}

export const PROMOS: Promo[] = [
  {
    id: 'pr-1',
    code: 'WELCOME20',
    kind: 'percent',
    value: 20,
    minOrderPiasters: 10000,
    status: 'active',
    approvedBy: 'Marketak',
    startsAt: '2026-12-01',
    expiresAt: '2027-01-31',
    redemptions: 148,
  },
  {
    id: 'pr-2',
    code: 'FREEDEL',
    kind: 'delivery',
    value: 2500,
    minOrderPiasters: 15000,
    status: 'active',
    approvedBy: 'Marketak',
    startsAt: '2026-11-01',
    expiresAt: null,
    redemptions: 62,
  },
  {
    id: 'pr-3',
    code: 'GRILL10',
    kind: 'percent',
    value: 10,
    minOrderPiasters: 0,
    status: 'pending',
    approvedBy: null,
    startsAt: '2026-12-05',
    expiresAt: '2026-12-20',
    redemptions: 0,
  },
  {
    id: 'pr-4',
    code: 'EID25',
    kind: 'fixed',
    value: 2550,
    minOrderPiasters: 100000,
    status: 'draft',
    approvedBy: null,
    startsAt: '2027-03-01',
    expiresAt: '2027-03-10',
    redemptions: 0,
  },
  {
    id: 'pr-5',
    code: 'RAMADAN',
    kind: 'fixed',
    value: 5000,
    minOrderPiasters: 25000,
    status: 'expired',
    approvedBy: 'Marketak',
    startsAt: '2026-03-01',
    expiresAt: '2026-04-10',
    redemptions: 210,
  },
];

/** Today as an ISO day, so "has it ended" is a plain string comparison. */
export function todayIso(now: Date = new Date()): string {
  return now.toISOString().slice(0, 10);
}

/** True when the code's last day is behind us, whatever its stored status says. */
export function isEnded(promo: Promo, today: string = todayIso()): boolean {
  return promo.expiresAt !== null && promo.expiresAt < today;
}

/** True when the code is live right now: approved, inside its dates, not ended. */
export function isLive(promo: Promo, today: string = todayIso()): boolean {
  if (isEnded(promo, today)) return false;
  return promo.status === 'active' && promo.startsAt <= today;
}

export function liveCount(promos: Promo[], today: string = todayIso()): number {
  return promos.filter((promo) => isLive(promo, today)).length;
}

export type PromoFilter = 'all' | 'live' | 'off';

export function filterPromos(
  promos: Promo[],
  filter: PromoFilter,
  today: string = todayIso(),
): Promo[] {
  if (filter === 'all') return promos;
  if (filter === 'live') return promos.filter((promo) => isLive(promo, today));
  return promos.filter((promo) => !isLive(promo, today));
}
