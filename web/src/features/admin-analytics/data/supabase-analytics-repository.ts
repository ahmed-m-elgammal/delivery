import type { SupabaseClient } from '@supabase/supabase-js';
import {
  AnalyticsError,
  analyticsFailureFor,
  parseCashPosition,
  parseRevenue,
  parseRiderEconomics,
  type CashPosition,
  type KpiPeriod,
  type Revenue,
  type RiderEconomics,
} from '../domain/analytics.ts';
import type { AnalyticsRepository } from './analytics-repository.ts';

/** Runs on the signed-in admin's session; a non-admin gets 42501 back. */
export function createSupabaseAnalyticsRepository(client: SupabaseClient): AnalyticsRepository {
  const fail = (error: { code?: string; message?: string } | null): never => {
    throw new AnalyticsError(analyticsFailureFor(error));
  };
  return {
    async cashPosition(): Promise<CashPosition> {
      const { data, error } = await client.rpc('admin_cash_position');
      if (error) fail(error);
      return parseCashPosition(data);
    },
    async revenue(period: KpiPeriod): Promise<Revenue> {
      const { data, error } = await client.rpc('admin_revenue', { p_period: period });
      if (error) fail(error);
      return parseRevenue(data);
    },
    async riderEconomics(period: KpiPeriod): Promise<RiderEconomics> {
      const { data, error } = await client.rpc('admin_rider_economics', { p_period: period });
      if (error) fail(error);
      return parseRiderEconomics(data);
    },
  };
}
