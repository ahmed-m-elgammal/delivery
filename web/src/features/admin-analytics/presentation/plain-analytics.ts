// The plain-language layer for the money cards: a takeaway sentence per
// section and a named worst offender, built from the same figures the tables
// show. Pure functions, so the wording rules are tested without a browser.
import type { CashPosition, Revenue, RiderEconomics } from '../domain/analytics.ts';
import { formatPlural } from '../../../lib/format.ts';

type T = (key: string, vars?: Record<string, string | number>) => string;
type Locale = 'ar' | 'en';

export type Plain = { key: string; vars: Record<string, string | number> };

/** The nouns these sentences count, each with four agreeing forms. */
export type AnalyticsNoun = 'rider' | 'delivery' | 'hour';

export type PlainFormat = {
  money: (piasters: number) => string;
  count: (value: number) => string;
  /** A count with its noun, agreeing at every plural branch. Required: a bare
   *  count in front of a noun is the bug this formatter exists to prevent. */
  countNoun: (value: number, noun: AnalyticsNoun) => string;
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
      hours: f.countNoun(cash.atRisk.ageHours, 'hour'),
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

/**
 * The part of the money card's rider pay that belongs to no rider row on the
 * riders card: earnings booked to vendor riders, or to riders no longer on the
 * platform. Zero today, and it is shown only when it is not.
 */
export function riderPayUnallocated(revenue: Revenue, economics: RiderEconomics): number {
  const allocated = economics.riders.reduce((sum, row) => sum + row.earningsPiasters, 0);
  return revenue.riderEarningsPiasters - allocated;
}

/**
 * The remainder line's value, or null when there is nothing to say.
 *
 * The line appears when the two account sets do not give the same number, not
 * merely when the arithmetic is non-zero: equal sums mean the money card's
 * rider pay is entirely the riders the card below shows. The rider set is a
 * subset of the ledger total, so a negative cannot happen on real data; if it
 * ever did, it would be a bug in the query rather than a screen, so it is
 * clamped here and never printed.
 */
export function riderPayRemainder(revenue: Revenue, economics: RiderEconomics): number | null {
  const gap = riderPayUnallocated(revenue, economics);
  if (gap === 0) return null;
  return Math.max(0, gap);
}

/** Deliveries, what the riders earned, and what the platform kept. */
export function ridersLead(economics: RiderEconomics, f: PlainFormat, t: T, locale: Locale): Plain {
  const deliveries = economics.riders.reduce((sum, row) => sum + row.deliveries, 0);
  const earnings = economics.riders.reduce((sum, row) => sum + row.earningsPiasters, 0);
  const kept = economics.riders.reduce((sum, row) => sum + row.commissionPiasters, 0);
  // "one rider made ... and earned ..." needs the verb to agree with the rider
  // count, so the count family carries the clause and the delivery count
  // agrees inside it.
  const ridersClause = formatPlural(economics.riders.length, locale, t, {
    one: 'admin.plain.analytics.riders.clause.one',
    two: 'admin.plain.analytics.riders.clause.two',
    few: 'admin.plain.analytics.riders.clause.few',
    many: 'admin.plain.analytics.riders.clause.many',
  }, {
    deliveries: f.countNoun(deliveries, 'delivery'),
    earnings: f.money(earnings),
  });
  return {
    key: 'admin.plain.analytics.riders.lead',
    vars: { ridersClause, kept: f.money(kept) },
  };
}
