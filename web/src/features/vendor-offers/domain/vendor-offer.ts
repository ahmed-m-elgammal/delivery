// A shop's offer, as the vendor dashboard writes it and the customer's deals
// rail reads it (0341).
//
// The claim is not the vendor's to publish: submit_vendor_offer writes a
// pending row, review_vendor_offer approves or rejects it, and only an approved
// row inside its window reaches catalog_vendor_cards. So this screen can send a
// claim and can never make one live, and the copy below says exactly that
// instead of promising the customer will see it.

export type VendorOfferStatus = 'pending' | 'approved' | 'rejected';

export interface VendorOffer {
  id: string;
  labelEn: string;
  labelAr: string;
  /** ISO instants, as the row carries them. */
  startsAt: string;
  endsAt: string;
  status: VendorOfferStatus;
  /** What the reviewer wrote, shown on a rejection. Empty otherwise. */
  reviewNote: string;
}

/** Where an offer stands for the shop that wrote it. */
export type OfferState = 'pending' | 'live' | 'ended' | 'rejected';

export type VendorOfferFailure =
  | 'labelNeedsBothLanguages'
  | 'labelTooLong'
  | 'invalidWindow'
  | 'alreadyOver'
  | 'notYourVendor'
  | 'notSignedIn'
  | 'oneLiveOfferPerShop'
  | 'alreadyReviewed'
  | 'onlyAnAdminReviews'
  | 'notFound'
  | 'failed';

/** The longest side the row accepts (0341's check constraint). */
export const MAX_LABEL_LENGTH = 60;

const text = (value: unknown): string => (typeof value === 'string' ? value : '');

/** One row of vendor_offers, read defensively: a bad row shows blank, never throws. */
export function parseOfferRow(row: Record<string, unknown>): VendorOffer {
  const label = (row.label ?? {}) as Record<string, unknown>;
  const status = text(row.status);
  return {
    id: text(row.id),
    labelEn: text(label.en),
    labelAr: text(label.ar),
    startsAt: text(row.starts_at),
    endsAt: text(row.ends_at),
    status:
      status === 'approved' || status === 'rejected' ? status : 'pending',
    reviewNote: text(row.review_note),
  };
}

/** What is wrong with the words, or null when both languages are there. */
export function labelProblem(
  labelEn: string,
  labelAr: string,
): VendorOfferFailure | null {
  const en = labelEn.trim();
  const ar = labelAr.trim();
  if (!en || !ar) return 'labelNeedsBothLanguages';
  if (en.length > MAX_LABEL_LENGTH || ar.length > MAX_LABEL_LENGTH) {
    return 'labelTooLong';
  }
  return null;
}

/** What is wrong with the window, or null when it is one that can still run. */
export function windowProblem(
  startsAt: string,
  endsAt: string,
  now: Date,
): VendorOfferFailure | null {
  const start = Date.parse(startsAt);
  const end = Date.parse(endsAt);
  if (Number.isNaN(start) || Number.isNaN(end) || end <= start) {
    return 'invalidWindow';
  }
  if (end <= now.getTime()) return 'alreadyOver';
  return null;
}

/**
 * The first thing that would stop the send, checked here so the vendor reads a
 * sentence in their own language instead of a refusal from the database. The
 * function checks the same three things again, because a screen is not a gate.
 */
export function offerProblem(
  input: { labelEn: string; labelAr: string; startsAt: string; endsAt: string },
  now: Date,
): VendorOfferFailure | null {
  return (
    labelProblem(input.labelEn, input.labelAr) ??
    windowProblem(input.startsAt, input.endsAt, now)
  );
}

/** The `offer:<code>` a function raised, as this screen names it. */
export function offerFailureFor(message: string): VendorOfferFailure {
  const code = message.startsWith('offer:')
    ? message.slice('offer:'.length)
    : '';
  switch (code) {
    case 'label_needs_both_languages':
      return 'labelNeedsBothLanguages';
    case 'invalid_window':
      return 'invalidWindow';
    case 'already_over':
      return 'alreadyOver';
    case 'not_your_vendor':
      return 'notYourVendor';
    case 'not_signed_in':
      return 'notSignedIn';
    case 'one_live_offer_per_shop':
      return 'oneLiveOfferPerShop';
    case 'already_reviewed':
      return 'alreadyReviewed';
    case 'only_an_admin_reviews':
      return 'onlyAnAdminReviews';
    case 'not_found':
      return 'notFound';
    default:
      return 'failed';
  }
}

/**
 * Where one row stands. Approved but past its end is "ended", not "live": the
 * rail has already stopped drawing it, and a dashboard that still called it live
 * would be telling the vendor something the customer no longer sees.
 */
export function offerState(offer: VendorOffer, now: Date): OfferState {
  if (offer.status === 'rejected') return 'rejected';
  if (offer.status === 'pending') return 'pending';
  return Date.parse(offer.endsAt) > now.getTime() ? 'live' : 'ended';
}

/** An ISO instant from a `datetime-local` value, or '' when it is not one. */
export function isoFromLocal(value: string): string {
  const at = Date.parse(value);
  return Number.isNaN(at) ? '' : new Date(at).toISOString();
}

/** A `datetime-local` value for an instant, in the dashboard's own zone. */
export function localFromIso(iso: string): string {
  const at = Date.parse(iso);
  if (Number.isNaN(at)) return '';
  const d = new Date(at);
  const pad = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}
