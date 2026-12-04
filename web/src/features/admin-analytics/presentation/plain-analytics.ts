// The plain-language layer for the money cards: a takeaway sentence per
// section and a named worst offender, built from the same figures the tables
// show. Pure functions, so the wording rules are tested without a browser.
import type { CashPosition, Revenue, RiderEconomics } from '../domain/analytics.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = {
  money: (piasters: number) => string;
  count: (value: number) => string;
};

/** What the platform kept, and what the discounts cost. */
export function revenueLead(revenue: Revenue, f: PlainFormat): Plain {
  return {
    key: 'admin.plain.analytics.revenue.lead',
    vars: {
      net: f.money(revenue.netPiasters),
      discounts: f.money(Math.abs(revenue.promoCostPiasters)),
    },
  };
}

/** The day that made the most money, when there is more than one day to compare. */
export function revenueBestDay(
  revenue: Revenue,
  dayLabel: (day: string) => string,
  f: PlainFormat,
): Plain | null {
  const days = revenue.byDay.filter((row) => row.netPiasters !== 0);
  if (days.length < 2) return null;
  const best = days.reduce((top, row) => (row.netPiasters > top.netPiasters ? row : top));
  if (best.netPiasters <= 0) return null;
  return {
    key: 'admin.plain.analytics.revenue.bestDay',
    vars: { day: dayLabel(best.day), net: f.money(best.netPiasters) },
  };
}

/** Cash the riders hold, and how much of it has sat longer than the limit. */
export function cashLead(cash: CashPosition, f: PlainFormat): Plain {
  return {
    key: 'admin.plain.analytics.cash.lead',
    vars: {
      riders: f.money(cash.totals.riderCashPiasters),
      late: f.money(cash.atRisk.riderCashPiasters),
      hours: f.count(cash.atRisk.ageHours),
    },
  };
}

/** The rider holding the most cash, so the name is in the sentence. */
export function cashWorstHolder(cash: CashPosition, f: PlainFormat): Plain | null {
  if (cash.riders.length === 0) return null;
  const worst = cash.riders.reduce((top, row) => (row.balancePiasters > top.balancePiasters ? row : top));
  if (worst.balancePiasters <= 0) return null;
  return {
    key: 'admin.plain.analytics.cash.worst',
    vars: { name: worst.name, balance: f.money(worst.balancePiasters) },
  };
}

/** Deliveries, what the riders earned, and what the platform kept. */
export function ridersLead(economics: RiderEconomics, f: PlainFormat): Plain {
  const deliveries = economics.riders.reduce((sum, row) => sum + row.deliveries, 0);
  const earnings = economics.riders.reduce((sum, row) => sum + row.earningsPiasters, 0);
  const kept = economics.riders.reduce((sum, row) => sum + row.commissionPiasters, 0);
  return {
    key: 'admin.plain.analytics.riders.lead',
    vars: {
      riders: f.count(economics.riders.length),
      deliveries: f.count(deliveries),
      earnings: f.money(earnings),
      kept: f.money(kept),
    },
  };
}
