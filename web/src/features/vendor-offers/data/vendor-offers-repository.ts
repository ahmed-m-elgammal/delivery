import type { SupabaseClient } from '@supabase/supabase-js';
import {
  offerFailureFor,
  parseOfferRow,
  type VendorOffer,
  type VendorOfferFailure,
} from '../domain/vendor-offer.ts';

export class VendorOffersError extends Error {
  readonly code: VendorOfferFailure;
  constructor(code: VendorOfferFailure) {
    super(code);
    this.code = code;
  }
}

export interface SubmitOfferInput {
  vendorId: string;
  labelEn: string;
  labelAr: string;
  /** ISO instants; the screen converts its own date fields. */
  startsAt: string;
  endsAt: string;
}

export interface VendorOffersRepository {
  /** This shop's offers, newest first, every status. */
  listMine(vendorId: string): Promise<VendorOffer[]>;
  /** Queues a claim; answers the new row's id. */
  submit(input: SubmitOfferInput): Promise<string>;
}

/**
 * Runs on the signed-in vendor's own session. Reading is allowed by 0341's
 * staff policy (is_vendor_member); writing is only submit_vendor_offer, which
 * writes a pending row and nothing else - approving is review_vendor_offer,
 * which refuses a non-admin with 42501.
 */
export function createSupabaseVendorOffersRepository(
  client: SupabaseClient,
): VendorOffersRepository {
  return {
    async listMine(vendorId) {
      const { data, error } = await client
        .from('vendor_offers')
        .select('id, label, starts_at, ends_at, status, review_note')
        .eq('vendor_id', vendorId)
        .order('submitted_at', { ascending: false });
      if (error) throw new VendorOffersError('failed');
      return ((data ?? []) as Record<string, unknown>[]).map(parseOfferRow);
    },

    async submit({ vendorId, labelEn, labelAr, startsAt, endsAt }) {
      const { data, error } = await client.rpc('submit_vendor_offer', {
        p_vendor_id: vendorId,
        p_label: { ar: labelAr.trim(), en: labelEn.trim() },
        p_starts_at: startsAt,
        p_ends_at: endsAt,
      });
      if (error) throw new VendorOffersError(offerFailureFor(error.message));
      return typeof data === 'string' ? data : '';
    },
  };
}
