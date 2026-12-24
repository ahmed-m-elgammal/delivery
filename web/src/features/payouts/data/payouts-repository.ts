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

function daysAgo(days: number): string {
  return new Date(Date.now() - days * 86_400_000).toISOString();
}

/** Demo build, no backend: a week of a branch's ledger, so the screen can be
 *  read and argued about without a database. One order was refused and still
 *  owes the vendor, one correction came back, one payout already went out.
 *  The correction carries no note: a note is the admin's own words, typed in
 *  whichever language he typed, so the demo shows the translated fallback
 *  instead of English prose in the middle of the Arabic screen.
 *  A payout is a negative ledger entry, the way 0059 writes it, so the screen
 *  shows it to the vendor as money he received. */
const DEMO_BODY: PayoutsBody = {
  food: 87_400,
  refusals: 6_500,
  adjustments: -2_500,
  settled: 60_000,
  balance: 31_400,
  last_settlement: { at: daysAgo(4), amount: 60_000 },
  rows: [
    { id: 7, entry_type: 'vendor_food_due', amount: 24_500, note: null, created_at: daysAgo(0), order_code: 'MK-1BE23A' },
    { id: 6, entry_type: 'vendor_food_due', amount: 18_900, note: null, created_at: daysAgo(1), order_code: 'MK-1BE1F4' },
    { id: 5, entry_type: 'refusal_food_due', amount: 6_500, note: null, created_at: daysAgo(1), order_code: 'MK-1BD9C2' },
    { id: 4, entry_type: 'adjustment', amount: -2_500, note: null, created_at: daysAgo(2), order_code: 'MK-1BD4A8' },
    { id: 3, entry_type: 'vendor_food_due', amount: 31_250, note: null, created_at: daysAgo(3), order_code: 'MK-1BC8E1' },
    { id: 2, entry_type: 'settlement', amount: -60_000, note: null, created_at: daysAgo(4), order_code: null },
    { id: 1, entry_type: 'vendor_food_due', amount: 12_750, note: null, created_at: daysAgo(5), order_code: 'MK-1BB2D7' },
  ],
};

/** Demo build, no backend. */
export const demoPayoutsRepository: PayoutsRepository = {
  async read() {
    return parsePayouts(DEMO_BODY);
  },
};
