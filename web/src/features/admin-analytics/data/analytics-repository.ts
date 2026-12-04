// Seam for the analytics screen. Each call is one admin RPC from 0068 that
// returns an aggregate: the screen never reads orders or ledger rows directly.
import type { CashPosition, KpiPeriod, Revenue, RiderEconomics } from '../domain/analytics.ts';

export interface AnalyticsRepository {
  /** A position as of now: who holds money and who is owed. */
  cashPosition(): Promise<CashPosition>;
  revenue(period: KpiPeriod): Promise<Revenue>;
  riderEconomics(period: KpiPeriod): Promise<RiderEconomics>;
}
