import type { SupabaseClient } from '@supabase/supabase-js';
import {
  draftToFields,
  failureFor,
  type Promo,
  type PromoDraft,
  type PromoFailure,
  type VendorPromo,
  type VendorPromoStatus,
} from '../domain/promos.ts';

export class PromosError extends Error {
  readonly code: PromoFailure;
  constructor(code: PromoFailure) {
    super(code);
    this.code = code;
  }
}

export interface PromosRepository {
  /** Every platform promo, newest first. */
  list(): Promise<Promo[]>;
  /** Creates the promo, or edits it when the draft has an id. */
  save(draft: PromoDraft): Promise<void>;
  setActive(id: string, active: boolean): Promise<void>;
  /** Every vendor's own codes, the ones waiting on a decision first (0142). */
  listVendor(): Promise<VendorPromo[]>;
  /** Puts a waiting vendor code live, recording who approved it. */
  approve(id: string): Promise<void>;
  /** Refuses a waiting vendor code; approved_by stays empty. */
  reject(id: string): Promise<void>;
}

const num = (value: unknown): number | null =>
  value === null || value === undefined ? null : Number(value);

/** One element of admin_promos_list. */
export function parsePromo(row: Record<string, unknown>): Promo {
  return {
    id: String(row.id),
    code: String(row.code),
    appliesTo: row.appliesTo as Promo['appliesTo'],
    discountType: row.discountType as Promo['discountType'],
    value: num(row.value),
    maxDiscount: num(row.maxDiscount),
    totalLimit: num(row.totalLimit),
    startsAt: String(row.startsAt),
    expiresAt: String(row.expiresAt),
    reuseMode: row.reuseMode as Promo['reuseMode'],
    state: row.state as Promo['state'],
    uses: Number(row.uses ?? 0),
    discountGiven: Number(row.discountGiven ?? 0),
  };
}

/** One element of admin_vendor_promos. */
export function parseVendorPromo(row: Record<string, unknown>): VendorPromo {
  const name = (row.vendorName ?? {}) as { ar?: string; en?: string };
  return {
    id: String(row.id),
    code: String(row.code),
    vendorName: { ar: String(name.ar ?? ''), en: String(name.en ?? name.ar ?? '') },
    appliesTo: row.appliesTo as VendorPromo['appliesTo'],
    discountType: row.discountType as VendorPromo['discountType'],
    value: num(row.value),
    maxDiscount: num(row.maxDiscount),
    totalLimit: num(row.totalLimit),
    startsAt: String(row.startsAt),
    expiresAt: String(row.expiresAt),
    status: String(row.status) as VendorPromoStatus,
    approvedByName: row.approvedByName ? String(row.approvedByName) : null,
    uses: Number(row.uses ?? 0),
    discountGiven: Number(row.discountGiven ?? 0),
  };
}

/** Runs as the signed-in admin; the server functions refuse anyone else. */
export function createSupabasePromosRepository(client: SupabaseClient): PromosRepository {
  return {
    async list() {
      const { data, error } = await client.rpc('admin_promos_list');
      if (error) throw new PromosError(failureFor(error));
      return ((data ?? []) as Record<string, unknown>[]).map(parsePromo);
    },

    async save(draft) {
      const fields = draftToFields(draft);
      const { error } = draft.id
        ? await client.rpc('admin_update_promo', { p_promo_id: draft.id, p_patch: fields })
        : await client.rpc('admin_create_promo', {
            p_code: fields.code,
            p_applies_to: fields.applies_to,
            p_discount_type: fields.discount_type,
            p_expires_at: fields.expires_at,
            p_value: fields.value,
            p_max_discount: fields.max_discount,
            p_total_limit: fields.total_limit,
            p_starts_at: fields.starts_at,
            p_reuse_mode: fields.reuse_mode,
          });
      if (error) throw new PromosError(failureFor(error));
    },

    async setActive(id, active) {
      const { error } = await client.rpc('admin_set_promo_active', {
        p_promo_id: id,
        p_active: active,
      });
      if (error) throw new PromosError(failureFor(error));
    },

    async listVendor() {
      const { data, error } = await client.rpc('admin_vendor_promos');
      if (error) throw new PromosError(failureFor(error));
      return ((data ?? []) as Record<string, unknown>[]).map(parseVendorPromo);
    },

    async approve(id) {
      const { error } = await client.rpc('admin_approve_vendor_promo', { p_promo_id: id });
      if (error) throw new PromosError(failureFor(error));
    },

    async reject(id) {
      const { error } = await client.rpc('admin_reject_vendor_promo', { p_promo_id: id });
      if (error) throw new PromosError(failureFor(error));
    },
  };
}

/** A build with no backend has no promos to manage. */
export const emptyPromosRepository: PromosRepository = {
  async list() {
    return [];
  },
  // A build with no Supabase config has nowhere to write. "That did not save"
  // would blame a save that never happened, so the write names its own reason.
  async save() {
    throw new PromosError('no_backend');
  },
  async setActive() {
    throw new PromosError('no_backend');
  },
  async listVendor() {
    return [];
  },
  async approve() {
    throw new PromosError('no_backend');
  },
  async reject() {
    throw new PromosError('no_backend');
  },
};
