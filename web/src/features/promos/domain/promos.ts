// The vendor's offers: the codes a branch runs, how much each takes off, when it
// runs, and where it stands with Marketak's approval.
//
// A vendor promo does not go live on the vendor's word: rules-v1 2.1 and 13.4
// and tasks 4.8 all require approval, so the status below carries the whole
// path from draft to live (schema-v1 promos: status, approved_by, starts_at,
// expires_at). The rows come from vendor_promos_list (0141); the shape here is
// the screen's, so a change on the server is one mapping and not a screen edit.

export type PromoKind = 'percent' | 'fixed' | 'delivery';

export type PromoStatus = 'draft' | 'pending' | 'active' | 'rejected' | 'expired';

export interface Promo {
  id: string;
  /** The code a customer types, kept in Latin letters like the menu prints it. */
  code: string;
  kind: PromoKind;
  /** Percent when kind is 'percent', piasters when kind is 'fixed' or 'delivery'. */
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

/** One element of vendor_promos_list: snake_case, days as ISO dates. */
export interface RawVendorPromo {
  id: string;
  code: string;
  applies_to: string;
  discount_type: string;
  value: number | string | null;
  max_discount: number | string | null;
  total_limit: number | null;
  starts_at: string;
  expires_at: string;
  status: string;
  approved_by_name: string | null;
  redemptions: number | string;
}

const KIND: Record<string, PromoKind> = {
  percent: 'percent',
  fixed: 'fixed',
  free_delivery: 'delivery',
};

const STATUS: PromoStatus[] = ['draft', 'pending', 'active', 'rejected', 'expired'];

export function parseVendorPromo(row: RawVendorPromo): Promo {
  const status = STATUS.find((one) => one === row.status) ?? 'draft';
  return {
    id: String(row.id),
    code: String(row.code),
    kind: KIND[row.discount_type] ?? 'fixed',
    value: Number(row.value ?? 0),
    // promos has no minimum-order column (0009), so no code carries one and the
    // screen says so rather than showing a number the database cannot honour
    minOrderPiasters: 0,
    status,
    approvedBy: row.approved_by_name?.trim() || null,
    startsAt: String(row.starts_at),
    expiresAt: row.expires_at ? String(row.expires_at) : null,
    redemptions: Number(row.redemptions ?? 0),
  };
}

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

/**
 * What the vendor's switch asks for, or null when the row cannot be switched.
 * On submits a draft for approval; off takes a live code back to draft. A
 * pending, rejected or ended code is not the vendor's to move.
 */
export function switchDirection(promo: Promo, today: string = todayIso()): boolean | null {
  if (isEnded(promo, today)) return null;
  if (promo.status === 'active') return false;
  if (promo.status === 'draft') return true;
  return null;
}
