import type { SupabaseClient } from '@supabase/supabase-js';
import {
  parseVendorPromo,
  type Promo,
  type RawVendorPromo,
} from '../domain/promos.ts';

/** The server's refusal codes after 'vendor_promo:', plus the screen's own two. */
export type VendorPromoFailure =
  | 'not_signed_in'
  | 'not_your_promo'
  | 'promo_not_found'
  | 'wrong_state'
  | 'promo_expired'
  | 'no_backend'
  | 'failed';

export class VendorPromosError extends Error {
  readonly code: VendorPromoFailure;
  constructor(code: VendorPromoFailure) {
    super(code);
    this.code = code;
  }
}

export function failureFor(message: string): VendorPromoFailure {
  const match = /^vendor_promo:(\w+)/.exec(message);
  return (match ? match[1] : 'failed') as VendorPromoFailure;
}

export interface VendorPromosRepository {
  /** The signed-in vendor's own codes, newest first. */
  list(branchId: string): Promise<Promo[]>;
  /** On submits a draft for approval; off takes a live code back to draft. */
  setActive(promoId: string, active: boolean): Promise<void>;
}

/**
 * Runs on the signed-in vendor's session. The branch names the vendor the
 * server checks membership against, so a signed-in person at another vendor's
 * branch gets the refusal instead of a list. Neither call can make a code live:
 * vendor_set_promo_active (0141) only moves a draft to pending.
 */
export function createSupabaseVendorPromosRepository(
  client: SupabaseClient,
): VendorPromosRepository {
  return {
    async list(branchId) {
      const { data, error } = await client.rpc('vendor_promos_list', {
        p_branch_id: branchId,
      });
      if (error) throw new VendorPromosError(failureFor(error.message));
      return ((data ?? []) as RawVendorPromo[]).map(parseVendorPromo);
    },

    async setActive(promoId, active) {
      const { error } = await client.rpc('vendor_set_promo_active', {
        p_promo_id: promoId,
        p_active: active,
      });
      if (error) throw new VendorPromosError(failureFor(error.message));
    },
  };
}
