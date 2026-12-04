// Seam for the operations screens. Each call is one admin RPC from 0069 that
// returns an aggregate: the screen never reads orders or parts rows directly.
import type { DispatchGaps, StuckOrders } from '../domain/dispatch.ts';
import type { KpiPeriod, OpsTiming, RefusalCost, RefusalGroup, VendorQuality } from '../domain/ops.ts';

export interface OpsRepository {
  timing(period: KpiPeriod): Promise<OpsTiming>;
  vendorQuality(period: KpiPeriod): Promise<VendorQuality>;
  refusalCost(period: KpiPeriod, group: RefusalGroup): Promise<RefusalCost>;
  /** Demand by weekday and hour, plus the parts still waiting for a rider. */
  dispatchGaps(period: KpiPeriod): Promise<DispatchGaps>;
  /** A live position: the parts stuck past their step's limit right now. */
  stuckOrders(): Promise<StuckOrders>;
}
