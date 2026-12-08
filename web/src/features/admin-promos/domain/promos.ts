// The platform promos as the admin dashboard writes them (migration 0067).
// A promo runs for whole Cairo days: it starts at the first day's midnight and
// ends at the midnight after the last day, so "last day" is inclusive. Money
// is integer piasters; the form takes pounds and converts here. The server
// checks every field again, this only saves the round trip.

import { addDays, cairoDayIso, cairoDayStart } from '../../hours/domain/hours.ts';

export type DiscountType = 'percent' | 'fixed' | 'free_delivery';
export type AppliesTo = 'products' | 'delivery_fee' | 'both';
export type ReuseMode = 'single_use' | 'reusable_until_expiry';
export type PromoState = 'live' | 'scheduled' | 'ended' | 'off';
export type PromoFilter = 'all' | 'live' | 'off';

export const DISCOUNT_TYPES: DiscountType[] = ['percent', 'fixed', 'free_delivery'];
export const APPLIES_TO: AppliesTo[] = ['products', 'delivery_fee', 'both'];
export const REUSE_MODES: ReuseMode[] = ['single_use', 'reusable_until_expiry'];
export const PROMO_FILTERS: PromoFilter[] = ['all', 'live', 'off'];

const CODE_PATTERN = /^[A-Za-z0-9_-]{3,32}$/;
const DAY_PATTERN = /^\d{4}-\d{2}-\d{2}$/;

/** One row of admin_promos_list. */
export interface Promo {
  id: string;
  code: string;
  appliesTo: AppliesTo;
  discountType: DiscountType;
  /** Percent, or piasters for a fixed discount. Null for free delivery. */
  value: number | null;
  /** Piasters. */
  maxDiscount: number | null;
  totalLimit: number | null;
  startsAt: string;
  expiresAt: string;
  reuseMode: ReuseMode;
  state: PromoState;
  uses: number;
  /** Piasters the code has taken off so far. */
  discountGiven: number;
}

/** One row of admin_vendor_promos (0142): a vendor's own code, for a decision. */
export type VendorPromoStatus = 'draft' | 'pending' | 'active' | 'rejected' | 'expired';

export interface VendorPromo {
  id: string;
  code: string;
  /** The vendor's name in both languages, as vendors.name holds it. */
  vendorName: { ar: string; en: string };
  appliesTo: AppliesTo;
  discountType: DiscountType;
  /** Percent, or piasters for a fixed discount. Null for free delivery. */
  value: number | null;
  maxDiscount: number | null;
  totalLimit: number | null;
  startsAt: string;
  expiresAt: string;
  status: VendorPromoStatus;
  /** Who approved it. Null while nobody has, including after a rejection. */
  approvedByName: string | null;
  uses: number;
  discountGiven: number;
}

/** Only a submission that is still waiting can be approved or rejected. */
export function canDecide(promo: VendorPromo): boolean {
  return promo.status === 'pending';
}

/** What the form holds. Numbers are strings while typed. `id` is null for a new promo. */
export interface PromoDraft {
  id: string | null;
  code: string;
  appliesTo: AppliesTo;
  discountType: DiscountType;
  /** Percent, or pounds for a fixed discount. */
  value: string;
  /** Pounds. Empty means no cap. */
  maxDiscount: string;
  /** Empty means no limit. */
  totalLimit: string;
  startDay: string;
  endDay: string;
  reuseMode: ReuseMode;
}

/** The server's error codes (admin_promos:<code>), plus 'failed' for anything else. */
export const FAILURE_CODES = [
  'not_signed_in',
  'not_admin',
  'promo_not_found',
  'promo_not_platform',
  // client-side only: the field was empty, so nothing was sent. The server's
  // promo_code_invalid stays the answer for a value that is there but wrong.
  'promo_code_required',
  'promo_code_invalid',
  'promo_code_taken',
  'promo_applies_invalid',
  'promo_type_invalid',
  'promo_value_invalid',
  'promo_max_discount_invalid',
  'promo_limit_invalid',
  'promo_dates_invalid',
  'promo_reuse_invalid',
  'promo_field_unknown',
  'promo_expired',
  // 0142: a decision on a vendor's submission
  'promo_not_vendor',
  'promo_not_pending',
  // 0142: a vendor code is products-only
  'promo_products_only',
  /** Nothing to save to: this build has no database behind it. */
  'no_backend',
  'failed',
] as const;
export type PromoFailure = (typeof FAILURE_CODES)[number];

export function emptyDraft(todayDay: string): PromoDraft {
  return {
    id: null,
    code: '',
    appliesTo: 'products',
    discountType: 'percent',
    value: '',
    maxDiscount: '',
    totalLimit: '',
    startDay: todayDay,
    endDay: addDays(todayDay, 29),
    reuseMode: 'single_use',
  };
}

/** Piasters as the pounds text the form shows: 1250 becomes "12.5". */
export function piastersToPounds(piasters: number): string {
  return String(piasters / 100);
}

/** "12.5" to 1250. Null when the text is not a pound amount with at most two decimals. */
export function poundsToPiasters(text: string): number | null {
  const clean = text.trim();
  if (!/^\d+(\.\d{1,2})?$/.test(clean)) return null;
  return Math.round(Number(clean) * 100);
}

export function promoToDraft(promo: Promo): PromoDraft {
  let value = '';
  if (promo.value !== null) {
    value = promo.discountType === 'fixed' ? piastersToPounds(promo.value) : String(promo.value);
  }
  return {
    id: promo.id,
    code: promo.code,
    appliesTo: promo.appliesTo,
    discountType: promo.discountType,
    value,
    maxDiscount: promo.maxDiscount === null ? '' : piastersToPounds(promo.maxDiscount),
    totalLimit: promo.totalLimit === null ? '' : String(promo.totalLimit),
    startDay: cairoDayIso(new Date(promo.startsAt).getTime()),
    endDay: cairoDayIso(new Date(promo.expiresAt).getTime() - 1),
    reuseMode: promo.reuseMode,
  };
}

/** The first problem with the form, or null when it can be sent. */
export function validateDraft(draft: PromoDraft): PromoFailure | null {
  if (draft.code.trim() === '') return 'promo_code_required';
  if (!CODE_PATTERN.test(draft.code.trim())) return 'promo_code_invalid';
  const value = draft.value.trim();
  if (draft.discountType === 'percent') {
    const percent = Number(value);
    if (value === '' || !Number.isFinite(percent) || percent <= 0 || percent > 100) {
      return 'promo_value_invalid';
    }
  } else if (draft.discountType === 'fixed') {
    const piasters = poundsToPiasters(value);
    if (piasters === null || piasters <= 0) return 'promo_value_invalid';
  }
  const cap = draft.maxDiscount.trim();
  if (cap !== '') {
    const piasters = poundsToPiasters(cap);
    if (piasters === null || piasters <= 0) return 'promo_max_discount_invalid';
  }
  const limit = draft.totalLimit.trim();
  if (limit !== '' && !/^[1-9]\d{0,8}$/.test(limit)) return 'promo_limit_invalid';
  if (!DAY_PATTERN.test(draft.startDay) || !DAY_PATTERN.test(draft.endDay) || draft.endDay < draft.startDay) {
    return 'promo_dates_invalid';
  }
  return null;
}

/** Every field, in the server's own keys. Call after validateDraft passed. */
export function draftToFields(draft: PromoDraft) {
  const free = draft.discountType === 'free_delivery';
  let value: number | null = null;
  if (!free) {
    value =
      draft.discountType === 'fixed'
        ? (poundsToPiasters(draft.value) as number)
        : Number(draft.value.trim());
  }
  const cap = draft.maxDiscount.trim();
  const limit = draft.totalLimit.trim();
  return {
    code: draft.code.trim(),
    applies_to: free ? 'delivery_fee' : draft.appliesTo,
    discount_type: draft.discountType,
    value,
    max_discount: cap === '' ? null : (poundsToPiasters(cap) as number),
    total_limit: limit === '' ? null : Number(limit),
    starts_at: new Date(cairoDayStart(draft.startDay)).toISOString(),
    expires_at: new Date(cairoDayStart(addDays(draft.endDay, 1))).toISOString(),
    reuse_mode: draft.reuseMode,
  };
}

export function filterPromos(promos: Promo[], filter: PromoFilter): Promo[] {
  if (filter === 'live') return promos.filter((promo) => promo.state === 'live');
  if (filter === 'off') return promos.filter((promo) => promo.state === 'off');
  return promos;
}

/** Which subtitle the screen prints. With no codes at all there is no count to
 *  report, and a zero on an empty page reads as a fact about the codes rather
 *  than about the page. */
export function subtitleKey(total: number): 'adminPromos.subtitle' | 'adminPromos.subtitleEmpty' {
  return total === 0 ? 'adminPromos.subtitleEmpty' : 'adminPromos.subtitle';
}

/** Which block the list shows: no codes at all, no codes under the filter, or the rows.
 *  The two empty cases look alike and mean different things, so the choice is made
 *  once here rather than inline where the two counts are one word apart. */
export function listState(total: number, visible: number): 'empty' | 'noMatch' | 'rows' {
  if (total === 0) return 'empty';
  return visible === 0 ? 'noMatch' : 'rows';
}

/** The toolbar keeps its create action unless the empty state is already carrying
 *  it, so clearing a filter never leaves fewer actions than the screen started with. */
export function toolbarCreate(total: number): boolean {
  return total > 0;
}

export function liveCount(promos: Promo[]): number {
  return promos.filter((promo) => promo.state === 'live').length;
}

/** admin_promos:<code> in a Supabase error becomes the typed failure. */
export function failureFor(error: { code?: string; message?: string } | null | undefined): PromoFailure {
  const match = /admin_promos:(\w+)/.exec(error?.message ?? '');
  const code = match?.[1] as PromoFailure | undefined;
  if (code && (FAILURE_CODES as readonly string[]).includes(code)) return code;
  if (error?.code === '42501') return 'not_admin';
  return 'failed';
}
