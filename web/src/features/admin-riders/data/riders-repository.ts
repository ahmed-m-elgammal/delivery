import type { SupabaseClient } from '@supabase/supabase-js';
import { fail } from '../../admin-money/domain/money-error.ts';
import { parseRider, type AdminRider, type RiderDecision, type RiderRow, type RiderVendorOption } from '../domain/riders.ts';

export interface RidersRepository {
  list(): Promise<AdminRider[]>;
  vendors(): Promise<RiderVendorOption[]>;
  create(email: string, vendorId: string | null): Promise<void>;
  decide(userId: string, decision: RiderDecision, requestedAt: string | null): Promise<void>;
  link(userId: string, vendorId: string | null): Promise<void>;
}

/** Every call runs as the signed-in admin; the server functions refuse anyone else. */
export function createSupabaseRidersRepository(client: SupabaseClient): RidersRepository {
  return {
    async list() {
      const { data, error } = await client.rpc('admin_riders_list');
      if (error) fail(error);
      return ((data ?? []) as RiderRow[]).map(parseRider);
    },
    async vendors() {
      const { data, error } = await client.from('vendors').select('id, name').order('slug');
      if (error) fail(error);
      return ((data ?? []) as { id: string; name: { ar?: string; en?: string } | null }[]).map((row) => ({
        id: row.id,
        nameAr: row.name?.ar || row.name?.en || '',
        nameEn: row.name?.en || row.name?.ar || '',
      }));
    },
    async create(email, vendorId) {
      const { error } = await client.rpc('admin_create_rider', { p_email: email, p_vendor: vendorId });
      if (error) fail(error);
    },
    async decide(userId, decision, requestedAt) {
      const { error } = await client.rpc('admin_decide_rider', {
        p_user: userId,
        p_decision: decision,
        p_expected_requested_at: requestedAt,
      });
      if (error) fail(error);
    },
    async link(userId, vendorId) {
      const { error } = await client.rpc('admin_link_rider', { p_user: userId, p_vendor: vendorId });
      if (error) fail(error);
    },
  };
}

/** Demo build, no backend: nobody to manage. */
export const emptyRidersRepository: RidersRepository = {
  async list() {
    return [];
  },
  async vendors() {
    return [];
  },
  async create() {},
  async decide() {},
  async link() {},
};
