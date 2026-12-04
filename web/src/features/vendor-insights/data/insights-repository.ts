import type { SupabaseClient } from '@supabase/supabase-js';
import { fail } from '../../admin-money/domain/money-error.ts';
import { parseInsights, type Insights, type InsightsBody, type InsightsPeriod } from '../domain/insights.ts';

export interface InsightsRepository {
  read(vendorId: string, period: InsightsPeriod): Promise<Insights>;
}

/** The vendor's own session; the server function refuses a vendor that is not theirs. */
export function createSupabaseInsightsRepository(client: SupabaseClient): InsightsRepository {
  return {
    async read(vendorId, period) {
      const { data, error } = await client.rpc('vendor_sales_insights', {
        p_vendor: vendorId,
        p_period: period,
      });
      if (error) fail(error);
      return parseInsights((data ?? {}) as InsightsBody);
    },
  };
}

/** Demo build, no backend: a shop with no orders yet. */
export const emptyInsightsRepository: InsightsRepository = {
  async read() {
    return parseInsights({});
  },
};
