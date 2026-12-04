// The plain-language layer for the overview screen: one takeaway sentence for
// today, a named strongest and weakest day, and the day rows the charts draw.
// Pure functions, so the wording rules are tested without a browser.
import type { AdminOverview, DayFigures } from '../domain/overview.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

/** How the screen turns a server number into words, in the current language. */
export type PlainFormat = {
  money: (piasters: number) => string;
  count: (value: number) => string;
};

/** What came in today, and what Marketak keeps of it. */
export function overviewLead(overview: AdminOverview, f: PlainFormat): Plain {
  const { today } = overview;
  if (today.placed === 0) {
    return { key: 'admin.plain.overview.leadQuiet', vars: {} };
  }
  return {
    key: 'admin.plain.overview.lead',
    vars: {
      orders: f.count(today.placed),
      sales: f.money(today.salesPiasters),
      kept: f.money(today.incomePiasters),
    },
  };
}

/** The strongest and weakest day by food sales, named, when there is more than one. */
export function overviewBestWorst(
  overview: AdminOverview,
  dayLabel: (day: string) => string,
  f: PlainFormat,
): Plain | null {
  const days = overview.recentDays.filter((row) => row.placed > 0);
  const only = days[0];
  if (!only) return null;
  if (days.length === 1) {
    return {
      key: 'admin.plain.overview.oneDay',
      vars: { day: dayLabel(only.day), sales: f.money(only.salesPiasters) },
    };
  }
  const sorted = [...days].sort((a, b) => b.salesPiasters - a.salesPiasters);
  const best = sorted[0];
  const worst = sorted[sorted.length - 1];
  if (!best || !worst) return null;
  return {
    key: 'admin.plain.overview.bestWorst',
    vars: {
      best: dayLabel(best.day),
      bestSales: f.money(best.salesPiasters),
      worst: dayLabel(worst.day),
      worstSales: f.money(worst.salesPiasters),
    },
  };
}

/** The window oldest first, the way the charts read from left to right. */
export function overviewDaysOldestFirst(overview: AdminOverview): DayFigures[] {
  return [...overview.recentDays].reverse();
}
