// The vendor's offers: the codes a branch runs, how much each takes off, when it
// runs, and where it stands with Marketak's approval.
//
// A vendor promo does not go live on the vendor's word: rules-v1 2.1 and 13.4
// and tasks 4.8 all require approval, so the status below carries the whole
// path from draft to live (schema-v1 promos: status, approved_by, starts_at,
// expires_at). A new code is created as a draft (0143), submitted by the switch
// (0141) and decided by the admin (0142). The rows come from
// vendor_promos_list; the shape here is the screen's.

import { addDays, cairoDayIso, cairoDayStart } from '../../hours/domain/hours.ts';

export type PromoKind = 'percent' | 'fixed' | 'delivery';

export type PromoStatus = 'draft' | 'pending' | 'active' | 'rejected' | 'expired';

export interface Promo {
  id: string;
  /** The code a customer types, kept in Latin letters like the menu prints it. */
  code: string;
  kind: PromoKind;
  /** Percent when kind is 'percent', piasters when kind is 'fixed'. Zero for free delivery. */
  value: number;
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

/** The server's refusal codes after 'vendor_promo:', plus the screen's own two. */
export const VENDOR_PROMO_FAILURES = [
  'not_signed_in',
  'not_your_promo',
  'promo_not_found',
  'wrong_state',
  'promo_expired',
  // client-side only: the form was incomplete, so nothing was sent
  'promo_code_required',
  'promo_code_invalid',
  'promo_code_taken',
  'promo_type_invalid',
  'promo_value_invalid',
  'promo_dates_invalid',
  // 0142/0143: a vendor code is products-only until a vendor-funded delivery
  // discount has somewhere to be booked
  'promo_products_only',
  /** Nothing to save to: this build has no database behind it. */
  'no_backend',
  'failed',
] as const;
export type VendorPromoFailure = (typeof VENDOR_PROMO_FAILURES)[number];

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

// ---------------------------------------------------------------------------
// A new code. Numbers stay strings while they are typed; the server checks them
// again, this only saves a round trip.
// ---------------------------------------------------------------------------

export interface NewPromo {
  code: string;
  kind: PromoKind;
  /** Percent, or pounds for a fixed discount. Empty for free delivery. */
  value: string;
  /** First day it works, as an ISO day. */
  startDay: string;
  /** Last day it works, as an ISO day. */
  endDay: string;
}

const CODE_PATTERN = /^[A-Za-z0-9_-]{3,32}$/;
const DAY_PATTERN = /^\d{4}-\d{2}-\d{2}$/;

export function emptyNewPromo(todayDay: string = todayIso()): NewPromo {
  return {
    code: '',
    kind: 'percent',
    value: '',
    startDay: todayDay,
    endDay: addDays(todayDay, 29),
  };
}

/** "12.5" to 1250. Null when the text is not a pound amount with at most two decimals. */
export function poundsToPiasters(text: string): number | null {
  const clean = text.trim();
  if (!/^\d+(\.\d{1,2})?$/.test(clean)) return null;
  return Math.round(Number(clean) * 100);
}

/** The first problem with the form, or null when it can be sent. */
export function validateNewPromo(draft: NewPromo): VendorPromoFailure | null {
  const code = draft.code.trim();
  if (code === '') return 'promo_code_required';
  if (!CODE_PATTERN.test(code)) return 'promo_code_invalid';
  // products-only: the server refuses a delivery code (0143), so the form says
  // so before sending one
  if (draft.kind === 'delivery') return 'promo_products_only';
  if (draft.kind === 'percent') {
    const percent = Number(draft.value.trim());
    if (draft.value.trim() === '' || !Number.isFinite(percent) || percent <= 0 || percent > 100) {
      return 'promo_value_invalid';
    }
  } else if (draft.kind === 'fixed') {
    const piasters = poundsToPiasters(draft.value);
    if (piasters === null || piasters <= 0) return 'promo_value_invalid';
  }
  if (
    !DAY_PATTERN.test(draft.startDay) ||
    !DAY_PATTERN.test(draft.endDay) ||
    draft.endDay < draft.startDay
  ) {
    return 'promo_dates_invalid';
  }
  return null;
}

/** The arguments vendor_create_promo takes. Call after validateNewPromo passed. */
export function newPromoFields(draft: NewPromo) {
  return {
    p_code: draft.code.trim(),
    p_discount_type: draft.kind,
    // a vendor code is products-only (0142), so the fee is never its target
    p_applies_to: 'products',
    p_value:
      draft.kind === 'fixed'
        ? (poundsToPiasters(draft.value) as number)
        : Number(draft.value.trim()),
    p_starts_at: new Date(cairoDayStart(draft.startDay)).toISOString(),
    p_expires_at: new Date(cairoDayStart(addDays(draft.endDay, 1))).toISOString(),
  };
}

/** The day a promo starts, as the screen shows it. */
export function promoDay(stamp: string): string {
  return cairoDayIso(new Date(stamp).getTime());
}
