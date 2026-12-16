import type { SupabaseClient } from '@supabase/supabase-js';
import {
  parseDispatchGaps,
  parseHeldTotal,
  parseStuckOrders,
  type DispatchGaps,
  type StuckOrders,
} from '../domain/dispatch.ts';
import {
  OpsError,
  opsFailureFor,
  parseOpsTiming,
  parseRefusalCost,
  parseVendorQuality,
  type KpiPeriod,
  type OpsTiming,
  type RefusalCost,
  type RefusalGroup,
  type VendorQuality,
} from '../domain/ops.ts';
import type { OpsRepository } from './ops-repository.ts';

/** Runs on the signed-in admin's session; a non-admin gets 42501 back. */
export function createSupabaseOpsRepository(client: SupabaseClient): OpsRepository {
  const fail = (error: { code?: string; message?: string } | null): never => {
    throw new OpsError(opsFailureFor(error));
  };
  return {
    async timing(period: KpiPeriod): Promise<OpsTiming> {
      const { data, error } = await client.rpc('admin_ops_timing', { p_period: period });
      if (error) fail(error);
      return parseOpsTiming(data);
    },
    async vendorQuality(period: KpiPeriod): Promise<VendorQuality> {
      const { data, error } = await client.rpc('admin_vendor_quality', { p_period: period });
      if (error) fail(error);
      return parseVendorQuality(data);
    },
    async refusalCost(period: KpiPeriod, group: RefusalGroup): Promise<RefusalCost> {
      const { data, error } = await client.rpc('admin_refusal_cost', { p_period: period, p_group: group });
      if (error) fail(error);
      return parseRefusalCost(data);
    },
    async dispatchGaps(period: KpiPeriod): Promise<DispatchGaps> {
      // The held figure is the held list's own read, one row deep: the number on
      // the tile and the rows it opens come from one predicate, so they cannot
      // disagree. Its failure costs the figure, never the screen.
      const [gaps, held] = await Promise.all([
        client.rpc('admin_dispatch_gaps', { p_period: period }),
        client.rpc('admin_held_orders', { p_size: 1 }),
      ]);
      if (gaps.error) fail(gaps.error);
      const parsed = parseDispatchGaps(gaps.data);
      return { ...parsed, heldOrders: held.error ? null : parseHeldTotal(held.data) };
    },
    async stuckOrders(): Promise<StuckOrders> {
      const { data, error } = await client.rpc('admin_stuck_orders');
      if (error) fail(error);
      return parseStuckOrders(data);
    },
  };
}
