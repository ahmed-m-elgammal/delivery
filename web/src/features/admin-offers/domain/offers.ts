// The offers popup as the admin dashboard writes it (offer_popups, migration
// 0047). Title and text are written in both languages. Dates are whole Cairo
// days: an offer starts at the first day's midnight and ends at the midnight
// after the last day, like a branch closure, so "end date" is inclusive.

import { westernDigits } from '../../../lib/format.ts';
import { addDays, cairoDayIso, cairoDayStart } from '../../hours/domain/hours.ts';

export const TITLE_MAX = 80;
export const BODY_MAX = 300;
const CODE_PATTERN = /^[A-Za-z0-9_-]{3,32}$/;

/** One offer_popups row as the dashboard reads it. */
export interface Offer {
  id: string;
  titleAr: string;
  titleEn: string;
  bodyAr: string;
  bodyEn: string;
  promoCode: string | null;
  /** ISO instants, as the table stores them. */
  startsAt: string;
  endsAt: string;
  isActive: boolean;
}

/** What the form holds. `id` is null for a new offer. */
export interface OfferDraft {
  id: string | null;
  titleAr: string;
  titleEn: string;
  bodyAr: string;
  bodyEn: string;
  promoCode: string;
  /** First day shown, 'YYYY-MM-DD'. */
  startDay: string;
  /** Last day shown, inclusive. */
  endDay: string;
  isActive: boolean;
}

export type OfferFailure =
  | 'title_missing'
  | 'title_long'
  | 'body_missing'
  | 'body_long'
  | 'code_invalid'
  | 'dates_invalid'
  | 'not_allowed'
  | 'failed';

export type OfferState = 'live' | 'scheduled' | 'ended' | 'off';

export function emptyDraft(todayDay: string): OfferDraft {
  return {
    id: null,
    titleAr: '',
    titleEn: '',
    bodyAr: '',
    bodyEn: '',
    promoCode: '',
    startDay: todayDay,
    endDay: addDays(todayDay, 6),
    isActive: true,
  };
}

export function offerToDraft(offer: Offer): OfferDraft {
  return {
    id: offer.id,
    titleAr: offer.titleAr,
    titleEn: offer.titleEn,
    bodyAr: offer.bodyAr,
    bodyEn: offer.bodyEn,
    promoCode: offer.promoCode ?? '',
    startDay: cairoDayIso(new Date(offer.startsAt).getTime()),
    endDay: cairoDayIso(new Date(offer.endsAt).getTime() - 1),
    isActive: offer.isActive,
  };
}

/** The first problem with the form, or null when it can be saved. */
export function validateDraft(draft: OfferDraft): OfferFailure | null {
  const titles = [draft.titleAr.trim(), draft.titleEn.trim()];
  if (titles.some((value) => value.length === 0)) return 'title_missing';
  if (titles.some((value) => value.length > TITLE_MAX)) return 'title_long';
  const bodies = [draft.bodyAr.trim(), draft.bodyEn.trim()];
  if (bodies.some((value) => value.length === 0)) return 'body_missing';
  if (bodies.some((value) => value.length > BODY_MAX)) return 'body_long';
  const code = draft.promoCode.trim();
  if (code.length > 0 && !CODE_PATTERN.test(code)) return 'code_invalid';
  const valid = /^\d{4}-\d{2}-\d{2}$/;
  if (!valid.test(draft.startDay) || !valid.test(draft.endDay) || draft.endDay < draft.startDay) {
    return 'dates_invalid';
  }
  return null;
}

/**
 * The write body for offer_popups. Call after validateDraft passed. Typed
 * Arabic-Indic digits are stored as Western digits 0-9 (Ali's rule), so the
 * app shows the same digits whichever keyboard the admin used.
 */
export function draftToRow(draft: OfferDraft) {
  const code = draft.promoCode.trim();
  return {
    title: { ar: westernDigits(draft.titleAr.trim()), en: westernDigits(draft.titleEn.trim()) },
    body: { ar: westernDigits(draft.bodyAr.trim()), en: westernDigits(draft.bodyEn.trim()) },
    promo_code: code.length > 0 ? code : null,
    starts_at: new Date(cairoDayStart(draft.startDay)).toISOString(),
    ends_at: new Date(cairoDayStart(addDays(draft.endDay, 1))).toISOString(),
    is_active: draft.isActive,
  };
}

/** Where an offer stands right now: what the app does with it. */
export function offerState(offer: Offer, nowMs: number): OfferState {
  if (!offer.isActive) return 'off';
  if (nowMs < new Date(offer.startsAt).getTime()) return 'scheduled';
  if (nowMs >= new Date(offer.endsAt).getTime()) return 'ended';
  return 'live';
}

/** Newest start first, the order the app picks from. */
export function sortOffers(offers: Offer[]): Offer[] {
  return [...offers].sort(
    (a, b) => new Date(b.startsAt).getTime() - new Date(a.startsAt).getTime(),
  );
}

/** Maps a Supabase error (SQLSTATE code) to a line the screen translates. */
export function failureFor(code: string | undefined): OfferFailure {
  if (code === '42501') return 'not_allowed';
  if (code === '23514') return 'dates_invalid';
  return 'failed';
}
