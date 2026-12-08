import type { SupabaseClient } from '@supabase/supabase-js';
import {
  parseVendorPromo,
  type Promo,
  type RawVendorPromo,
  type VendorPromoFailure,
} from '../domain/promos.ts';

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

/** The arguments vendor_create_promo takes, from newPromoFields. */
export interface NewPromoArgs {
  p_code: string;
  p_discount_type: string;
  p_applies_to: string;
  p_value: number | null;
  p_starts_at: string;
  p_expires_at: string;
}

export interface VendorPromosRepository {
  /** The signed-in vendor's own codes, newest first. */
  list(branchId: string): Promise<Promo[]>;
  /** On submits a draft for approval; off takes a live code back to draft. */
  setActive(promoId: string, active: boolean): Promise<void>;
  /** Creates a code as a draft, which the vendor then submits. */
  create(branchId: string, fields: NewPromoArgs): Promise<void>;
}

/**
 * Runs on the signed-in vendor's session. The branch names the vendor the
 * server checks membership against, so a signed-in person at another vendor's
 * branch gets the refusal instead of a list. No call here can make a code live:
 * vendor_create_promo (0143) writes a draft and vendor_set_promo_active (0141)
 * only moves a draft to pending.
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

    async create(branchId, fields) {
      const { error } = await client.rpc('vendor_create_promo', {
        p_branch_id: branchId,
        ...fields,
      });
      if (error) throw new VendorPromosError(failureFor(error.message));
    },
  };
}
