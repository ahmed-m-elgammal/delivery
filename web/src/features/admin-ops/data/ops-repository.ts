// Seam for the operations screens. Each call is one admin RPC from 0069 that
// returns an aggregate: the screen never reads orders or parts rows directly.
import type { KpiPeriod, OpsTiming, RefusalCost, RefusalGroup, VendorQuality } from '../domain/ops.ts';

export interface OpsRepository {
  timing(period: KpiPeriod): Promise<OpsTiming>;
  vendorQuality(period: KpiPeriod): Promise<VendorQuality>;
  refusalCost(period: KpiPeriod, group: RefusalGroup): Promise<RefusalCost>;
}
