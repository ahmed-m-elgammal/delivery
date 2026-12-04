import type { SupabaseClient } from '@supabase/supabase-js';
import { fail } from '../../admin-money/domain/money-error.ts';
import { PAYOUTS_PAGE_SIZE, parsePayouts, type PayoutsBody, type PayoutsPage } from '../domain/payouts.ts';

export interface PayoutsRepository {
  read(vendorId: string, before: number | null): Promise<PayoutsPage>;
}

/** The vendor's own session; the server function refuses a vendor that is not theirs. */
export function createSupabasePayoutsRepository(client: SupabaseClient): PayoutsRepository {
  return {
    async read(vendorId, before) {
      const { data, error } = await client.rpc('vendor_payouts', {
        p_vendor: vendorId,
        p_limit: PAYOUTS_PAGE_SIZE,
        p_before: before,
      });
      if (error) fail(error);
      return parsePayouts((data ?? {}) as PayoutsBody);
    },
  };
}

/** Demo build, no backend: an account with nothing on it. */
export const emptyPayoutsRepository: PayoutsRepository = {
  async read() {
    return parsePayouts({});
  },
};
