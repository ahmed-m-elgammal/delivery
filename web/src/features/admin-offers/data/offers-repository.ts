import type { SupabaseClient } from '@supabase/supabase-js';
import {
  draftToRow,
  failureFor,
  sortOffers,
  type Offer,
  type OfferDraft,
  type OfferFailure,
} from '../domain/offers';

export class OffersError extends Error {
  readonly code: OfferFailure;
  constructor(code: OfferFailure) {
    super(code);
    this.code = code;
  }
}

export interface OffersRepository {
  /** Every offer, newest start first. */
  list(): Promise<Offer[]>;
  /** Creates the offer, or updates it when the draft has an id. */
  save(draft: OfferDraft): Promise<Offer>;
  setActive(id: string, isActive: boolean): Promise<void>;
  remove(id: string): Promise<void>;
}

interface OfferDbRow {
  id: string;
  title: { ar?: unknown; en?: unknown } | null;
  body: { ar?: unknown; en?: unknown } | null;
  promo_code: string | null;
  starts_at: string;
  ends_at: string;
  is_active: boolean;
}

const COLUMNS = 'id, title, body, promo_code, starts_at, ends_at, is_active';

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

export function parseOffer(row: OfferDbRow): Offer {
  return {
    id: row.id,
    titleAr: text(row.title?.ar),
    titleEn: text(row.title?.en),
    bodyAr: text(row.body?.ar),
    bodyEn: text(row.body?.en),
    promoCode: row.promo_code,
    startsAt: row.starts_at,
    endsAt: row.ends_at,
    isActive: row.is_active,
  };
}

/**
 * Runs on the signed-in admin's own session. The table's policies let an
 * approved admin read and write every row; anyone else is refused (42501).
 */
export function createSupabaseOffersRepository(client: SupabaseClient): OffersRepository {
  return {
    async list() {
      const { data, error } = await client.from('offer_popups').select(COLUMNS);
      if (error) throw new OffersError(failureFor(error.code));
      return sortOffers(((data ?? []) as OfferDbRow[]).map(parseOffer));
    },

    async save(draft) {
      const row = draftToRow(draft);
      const query = draft.id
        ? client.from('offer_popups').update(row).eq('id', draft.id)
        : client.from('offer_popups').insert(row);
      const { data, error } = await query.select(COLUMNS).single();
      if (error) throw new OffersError(failureFor(error.code));
      return parseOffer(data as OfferDbRow);
    },

    async setActive(id, isActive) {
      const { error } = await client.from('offer_popups').update({ is_active: isActive }).eq('id', id);
      if (error) throw new OffersError(failureFor(error.code));
    },

    async remove(id) {
      const { error } = await client.from('offer_popups').delete().eq('id', id);
      if (error) throw new OffersError(failureFor(error.code));
    },
  };
}
