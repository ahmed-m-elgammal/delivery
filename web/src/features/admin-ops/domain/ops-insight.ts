// What the operations screens say in plain words, from figures they already
// have. Pure functions, so the wording rules can be tested without a browser.
import { minutesSince } from '../../../lib/format.ts';
import type { DispatchHourRow, StuckOrder, UnassignedPart } from './dispatch.ts';
import type {
  OpsTiming,
  RefusalCost,
  RefusalCostRow,
  TimingNamedRow,
  VendorQuality,
  VendorQualityRow,
} from './ops.ts';

/** Vendors or riders with something delivered and a median, slowest first. */
export function slowest(rows: TimingNamedRow[]): TimingNamedRow[] {
  return rows
    .filter((row) => row.delivered > 0 && row.totalMed !== null)
    .sort((a, b) => (b.totalMed ?? 0) - (a.totalMed ?? 0) || a.name.localeCompare(b.name));
}

/** Where a delivered order's time goes: accept, prep, ride (medians, minutes). */
export function stageMinutes(timing: OpsTiming): { id: 'accept' | 'prep' | 'ride'; minutes: number }[] {
  const overall = timing.overall;
  if (!overall) return [];
  const stages = [
    { id: 'accept' as const, minutes: overall.acceptMed },
    { id: 'prep' as const, minutes: overall.prepMed },
    { id: 'ride' as const, minutes: overall.rideMed },
  ];
  return stages.flatMap((stage) => (stage.minutes === null ? [] : [{ id: stage.id, minutes: stage.minutes }]));
}

/** The stage that takes the longest, or null when nothing is measured. */
export function longestStage(timing: OpsTiming): 'accept' | 'prep' | 'ride' | null {
  const stages = stageMinutes(timing);
  const first = stages[0];
  if (!first) return null;
  return stages.reduce((best, stage) => (stage.minutes > best.minutes ? stage : best), first).id;
}

/** Share of all vendor parts that were rejected, in percent, or null with no parts. */
export function overallRejectRate(quality: VendorQuality): number | null {
  const parts = quality.vendors.reduce((sum, row) => sum + row.parts, 0);
  if (parts === 0) return null;
  const rejected = quality.vendors.reduce((sum, row) => sum + row.rejected, 0);
  return Math.round((rejected / parts) * 1000) / 10;
}

/** Vendors that turned parts down, highest reject rate first. */
export function mostRejecting(rows: VendorQualityRow[]): VendorQualityRow[] {
  return rows
    .filter((row) => row.rejectRate !== null && row.rejected > 0)
    .sort((a, b) => (b.rejectRate ?? 0) - (a.rejectRate ?? 0) || b.rejected - a.rejected);
}

/** The most expensive refusals first: delivery fee and food together. */
export function costliest(rows: RefusalCostRow[]): RefusalCostRow[] {
  return [...rows].sort(
    (a, b) => b.feeDebtPiasters + b.foodDebtPiasters - (a.feeDebtPiasters + a.foodDebtPiasters) || b.count - a.count,
  );
}

export function refusalOwed(refusal: RefusalCost): number {
  return refusal.total.feeDebtPiasters + refusal.total.foodDebtPiasters;
}

/** Orders by hour of the day across the window, all weekdays added together. */
export function hourTotals(rows: DispatchHourRow[]): { hour: number; parts: number; unassigned: number }[] {
  const byHour = new Map<number, { parts: number; unassigned: number }>();
  for (const row of rows) {
    const seen = byHour.get(row.hour) ?? { parts: 0, unassigned: 0 };
    byHour.set(row.hour, { parts: seen.parts + row.parts, unassigned: seen.unassigned + row.unassigned });
  }
  return [...byHour.entries()].sort((a, b) => a[0] - b[0]).map(([hour, v]) => ({ hour, ...v }));
}

/** Every hour of the day in order, with the hours that had no orders as zeros.
 *  The demand chart draws a line across this series, so six dead hours show as
 *  a floor instead of collapsing into one step between two busy ones. */
export function hourlySeries(
  rows: DispatchHourRow[],
  fromHour = 0,
  toHour = 23,
): { hour: number; parts: number; unassigned: number }[] {
  const totals = new Map(hourTotals(rows).map((row) => [row.hour, row]));
  const series: { hour: number; parts: number; unassigned: number }[] = [];
  for (let hour = fromHour; hour <= toHour; hour += 1) {
    series.push(totals.get(hour) ?? { hour, parts: 0, unassigned: 0 });
  }
  return series;
}

/** The hour with the most orders, or null when none came in. */
export function peakHour(rows: DispatchHourRow[]): { hour: number; parts: number } | null {
  const best = hourTotals(rows).reduce<{ hour: number; parts: number } | null>(
    (top, row) => (row.parts > (top?.parts ?? 0) ? { hour: row.hour, parts: row.parts } : top),
    null,
  );
  return best;
}

/** Waiting parts, longest wait first. */
/** A wait we can measure and a wait we cannot are two different populations. */
export function splitWaiting(rows: UnassignedPart[]): {
  known: UnassignedPart[];
  unmeasured: number;
  total: number;
} {
  const known = longestWaiting(rows.filter((row) => row.ageMin !== null));
  return { known, unmeasured: rows.length - known.length, total: rows.length };
}

/**
 * The number of parts waiting for a rider, which is every ready part with no
 * rider: the ones whose wait we measured plus the ones whose wait nobody
 * started (0095 keeps those in the list with no figure). The chart can only
 * draw the measured ones, so the tile and the lead add the rest back in;
 * otherwise the screen says "2 waiting" over a list of three rows, and a
 * dispatcher reads two undelivered orders where there are three.
 */
export function waitingParts(byHour: { unassigned: number }[], rows: UnassignedPart[]): number {
  const measured = byHour.reduce((sum, row) => sum + row.unassigned, 0);
  return measured + rows.filter((row) => row.ageMin === null).length;
}

export function longestWaiting(rows: UnassignedPart[]): UnassignedPart[] {
  // unknown waits sort last: they are not the longest, they are the ones we
  // cannot compare, and putting them first would claim they are the worst
  return [...rows].sort(
    (a, b) => (b.ageMin ?? -1) - (a.ageMin ?? -1) || a.orderCode.localeCompare(b.orderCode),
  );
}

/**
 * A duration the payload measured at its asOf, carried to the screen's own
 * clock: a figure baked at fetch time stops moving the moment the screen goes
 * stale, which is exactly when the reader needs it to keep counting.
 */
export function liveMinutes(payloadMinutes: number | null, asOf: string, nowMs: number): number | null {
  // A wait nobody measured does not start counting when the screen opens: it
  // stays unknown, and the screen says so.
  if (payloadMinutes === null) return null;
  return payloadMinutes + minutesSince(asOf, nowMs);
}

export function stuckByWaiting(rows: StuckOrder[]): Record<'vendor' | 'rider' | 'customer', number> {
  const counts = { vendor: 0, rider: 0, customer: 0 };
  for (const row of rows) counts[row.waitingOn] += 1;
  return counts;
}

/**
 * One row per order. An order stuck in two places is one stuck order with two
 * problems, so the worst part speaks for it and the count is orders, not parts.
 */
export function stuckOrdersByOrder(rows: StuckOrder[]): StuckOrder[] {
  const worst = new Map<string, StuckOrder>();
  for (const row of rows) {
    const current = worst.get(row.orderCode);
    if (!current || row.stuckOverMin > current.stuckOverMin) worst.set(row.orderCode, row);
  }
  return [...worst.values()];
}

/** The part furthest past its step limit. */
export function worstStuck(rows: StuckOrder[]): StuckOrder | null {
  return [...rows].sort((a, b) => b.stuckOverMin - a.stuckOverMin || a.orderCode.localeCompare(b.orderCode))[0] ?? null;
}
