// Seam for the growth screen. Each call is one admin RPC from 0070 that
// returns an aggregate: the screen never reads orders or ledger rows directly.
import type { KpiPeriod } from '../../admin-analytics/domain/analytics.ts';
import type { CustomerTrend, PromoEffect, VendorMargin } from '../domain/growth.ts';

export interface GrowthRepository {
  /** Platform promo cost against the repeat orders it came with. */
  promoEffect(period: KpiPeriod): Promise<PromoEffect>;
  /** Per vendor: sales, what the vendor is owed, commission, top 3 share. */
  vendorMargin(period: KpiPeriod): Promise<VendorMargin>;
  /** New and repeat customers, order value, orders per customer. */
  customerTrend(period: KpiPeriod): Promise<CustomerTrend>;
}
