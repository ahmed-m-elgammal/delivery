import type { SupabaseClient } from '@supabase/supabase-js';
import {
  AnalyticsError,
  analyticsFailureFor,
  type KpiPeriod,
} from '../../admin-analytics/domain/analytics.ts';
import {
  parseCustomerTrend,
  parsePromoEffect,
  parseVendorMargin,
  type CustomerTrend,
  type PromoEffect,
  type VendorMargin,
} from '../domain/growth.ts';
import type { GrowthRepository } from './growth-repository.ts';

/** Runs on the signed-in admin's session; a non-admin gets 42501 back. */
export function createSupabaseGrowthRepository(client: SupabaseClient): GrowthRepository {
  const fail = (error: { code?: string; message?: string } | null): never => {
    throw new AnalyticsError(analyticsFailureFor(error));
  };
  return {
    async promoEffect(period: KpiPeriod): Promise<PromoEffect> {
      const { data, error } = await client.rpc('admin_promo_effect', { p_period: period });
      if (error) fail(error);
      return parsePromoEffect(data);
    },
    async vendorMargin(period: KpiPeriod): Promise<VendorMargin> {
      const { data, error } = await client.rpc('admin_vendor_margin', { p_period: period });
      if (error) fail(error);
      return parseVendorMargin(data);
    },
    async customerTrend(period: KpiPeriod): Promise<CustomerTrend> {
      const { data, error } = await client.rpc('admin_customer_trend', { p_period: period });
      if (error) fail(error);
      return parseCustomerTrend(data);
    },
  };
}
