// What the money overview says in plain words, from the figures it already
// has. Pure functions, so the wording rules can be tested without a browser.
import type { AdminOverview, DayFigures } from './overview.ts';

/** The riders keep the part of the delivery fee Marketak does not (rules-v1). */
export function riderShare(day: DayFigures): number {
  return Math.max(0, day.feesPiasters - day.incomePiasters);
}

/** Oldest day first, the order a chart reads. */
export function chronological(overview: AdminOverview): DayFigures[] {
  return [...overview.recentDays].reverse();
}

/**
 * Today against the daily average of the earlier days shown, in percent. Null
 * when there are no earlier days or they averaged zero. Today is a part-day,
 * so the page says what it is compared with instead of calling it yesterday.
 */
export function changeVsEarlier(
  overview: AdminOverview,
  pick: (day: DayFigures) => number,
): number | null {
  const earlier = overview.recentDays.slice(1);
  if (earlier.length === 0) return null;
  const average = earlier.reduce((sum, day) => sum + pick(day), 0) / earlier.length;
  if (average === 0) return null;
  return ((pick(overview.today) - average) / average) * 100;
}

/** How many earlier days today is compared with: the window behind a delta. */
export function earlierDayCount(overview: AdminOverview): number {
  return Math.max(0, overview.recentDays.length - 1);
}

export type OverviewLeadKind = 'none' | 'someDelivered';

/** The sentence key for today: nothing delivered yet, or the usual one. */
export function leadKind(today: DayFigures): OverviewLeadKind {
  return today.delivered === 0 ? 'none' : 'someDelivered';
}
