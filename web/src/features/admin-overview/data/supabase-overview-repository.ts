import type { SupabaseClient } from '@supabase/supabase-js';
import type { AdminOverview, DayFigures } from '../domain/overview.ts';
import type { AdminOverviewRepository } from '../domain/overview-repository.ts';

interface DayRow {
  day: string;
  placed: number;
  open: number;
  delivered: number;
  lost: number;
  sales: number;
  fees: number;
  income: number;
  vendor_discount?: number;
  promo_cost?: number;
}

interface OverviewRow {
  commission_pct: number;
  today: string;
  days: DayRow[];
}

const figures = (row: DayRow): DayFigures => ({
  day: row.day,
  placed: Number(row.placed),
  open: Number(row.open),
  delivered: Number(row.delivered),
  lost: Number(row.lost),
  salesPiasters: Number(row.sales),
  feesPiasters: Number(row.fees),
  incomePiasters: Number(row.income),
  // 0193 added these; an older server simply omits them and they read as zero.
  vendorDiscountPiasters: Number(row.vendor_discount ?? 0),
  promoCostPiasters: Number(row.promo_cost ?? 0),
});

/** The server returns one row per Cairo day, newest first. */
export function parseOverview(row: OverviewRow): AdminOverview {
  const recentDays = row.days.map(figures);
  const today = recentDays.find((day) => day.day === row.today) ?? recentDays[0];
  if (!today) throw new Error('overview: no days returned');
  return { today, recentDays, commissionPct: Number(row.commission_pct) };
}

/** Runs on the admin's session; a non-admin gets 42501 and the screen shows its error state. */
export function createSupabaseOverviewRepository(client: SupabaseClient, days: number): AdminOverviewRepository {
  return {
    async load() {
      const { data, error } = await client.rpc('admin_overview', { p_days: days });
      if (error) throw new Error(`overview: ${error.code ?? 'failed'}`);
      return parseOverview(data as OverviewRow);
    },
  };
}
