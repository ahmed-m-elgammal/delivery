// What the money overview says in plain words, from the figures it already
// has. Pure functions, so the wording rules can be tested without a browser.
import type { AdminOverview, DayFigures } from './overview.ts';

/** The riders keep the part of the delivery fee Marketak does not (rules-v1). */
export function riderShare(day: DayFigures): number {
  return Math.max(0, day.feesPiasters - day.incomePiasters);
}

/**
 * What the vendors are owed: the food total less the discounts they funded
 * (0028: vendor_food_due = items_total - vendor_discount).
 *
 * Clamped at zero, which is a screen decision rather than the ledger's: a
 * vendor-funded discount larger than the food total would print 0 here while
 * the ledger carries the negative. No order has ever been in that state, and
 * a negative "owed" reads as a credit nobody has agreed to.
 */
export function vendorDue(day: DayFigures): number {
  return Math.max(0, day.salesPiasters - day.vendorDiscountPiasters);
}

/**
 * What the platform keeps: commission on the fees less what it funded in
 * promos, which is how settlements and analytics already net it.
 *
 * The promo figure comes from the order columns (0193: the parts'
 * promo_discount plus orders.delivery_discount). Analytics reads the ledger's
 * promo_cost entry (0068). The two agree on every fixture in the repo. Two
 * shapes are reasoned to diverge - an own-rider delivered order carrying a
 * platform promo, and a vendor-funded promo on the delivery fee - but neither
 * has been run through both functions, so treat that as a reason to look
 * rather than a known gap. If they ever disagree the ledger wins, because the
 * ledger is what was actually paid out; this screen reads the order columns
 * only because it is one aggregate over the day and should not need the
 * ledger to render.
 */
export function platformTake(day: DayFigures): number {
  return day.incomePiasters - day.promoCostPiasters;
}

/** The three parties the money splits into, in the order the screen shows them. */
export interface MoneySplit {
  vendors: number;
  riders: number;
  marketak: number;
  /** Everything the three add up to: what customers actually paid. */
  total: number;
}

export function moneySplit(day: DayFigures): MoneySplit {
  const vendors = vendorDue(day);
  const riders = riderShare(day);
  const marketak = platformTake(day);
  return { vendors, riders, marketak, total: vendors + riders + marketak };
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
