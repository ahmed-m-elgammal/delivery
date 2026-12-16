// Admin dispatch: demand by hour and weekday, the orders still waiting for a
// rider, and the parts stuck past their step's limit. Figures come from the
// 0069 RPCs admin_dispatch_gaps and admin_stuck_orders.

import type { KpiPeriod } from './ops.ts';

export interface DispatchHourRow {
  /** Cairo weekday, 0 = Sunday. */
  dow: number;
  hour: number;
  parts: number;
  unassigned: number;
  assignMedMin: number | null;
}

export interface UnassignedPart {
  orderCode: string;
  partId: string;
  status: string;
  vendorAr: string;
  vendorEn: string;
  rider: string | null;
  /** Null when the part never went ready: nobody can say how long it has waited. */
  ageMin: number | null;
}

export interface DispatchGaps {
  period: KpiPeriod;
  fromAt: string;
  toAt: string;
  days: number;
  asOf: string;
  held: number;
  /**
   * Orders waiting on a confirmation call (0201, 0202): the same read the held
   * list opens with, so the figure and the rows behind it cannot disagree.
   * Null when that read failed - the tile says nothing rather than guessing.
   */
  heldOrders?: number | null;
  /** Null until rider availability is recorded: the screen says "needs data". */
  ridersAvailable: number | null;
  byHour: DispatchHourRow[];
  unassigned: UnassignedPart[];
  /** Parts waiting in the window, or null when the server did not say. */
  unassignedTotal?: number | null;
}

export type WaitingOn = 'vendor' | 'rider' | 'customer';

export interface StuckOrder {
  orderCode: string;
  partId: string;
  status: string;
  ageMin: number;
  /** How far past the step's limit it is, in minutes. */
  stuckOverMin: number;
  waitingOn: WaitingOn;
  vendorAr: string;
  vendorEn: string;
  rider: string | null;
  alertFiredAt: string | null;
}

export interface StuckOrders {
  asOf: string;
  rows: StuckOrder[];
}

function num(value: unknown): number {
  const parsed = typeof value === 'string' ? Number(value) : value;
  return typeof parsed === 'number' && Number.isFinite(parsed) ? parsed : 0;
}

function maybeNum(value: unknown): number | null {
  if (value === null || value === undefined) return null;
  const parsed = typeof value === 'string' ? Number(value) : value;
  return typeof parsed === 'number' && Number.isFinite(parsed) ? parsed : null;
}

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

function maybeText(value: unknown): string | null {
  return typeof value === 'string' && value !== '' ? value : null;
}

function record(value: unknown): Record<string, unknown> {
  return (value ?? {}) as Record<string, unknown>;
}

function list(value: unknown): Record<string, unknown>[] {
  return Array.isArray(value) ? (value as Record<string, unknown>[]) : [];
}

/** vendors.name is jsonb {ar, en}; a plain string fills both sides rather than reading empty. */
function nameOf(value: unknown): { ar: string; en: string } {
  if (typeof value === 'string') return { ar: value, en: value };
  const name = (value ?? {}) as { ar?: unknown; en?: unknown };
  const ar = text(name.ar);
  const en = text(name.en);
  return { ar: ar || en, en: en || ar };
}

function waitingOn(value: unknown): WaitingOn {
  return value === 'rider' || value === 'customer' ? value : 'vendor';
}

/** The held orders total from admin_held_orders: { rows, nextCursor, total }. */
export function parseHeldTotal(json: unknown): number | null {
  const total = record(json).total;
  return total === undefined || total === null ? null : num(total);
}

export function parseDispatchGaps(json: unknown): DispatchGaps {
  const root = record(json);
  return {
    period: (text(root.period) || '7d') as KpiPeriod,
    fromAt: text(root.from_at),
    toAt: text(root.to_at),
    days: num(root.days),
    asOf: text(root.as_of),
    held: num(root.held),
    unassignedTotal:
      root.unassigned_total === undefined || root.unassigned_total === null
        ? null
        : num(root.unassigned_total),
    ridersAvailable: maybeNum(root.riders_available),
    byHour: list(root.by_hour).map((row) => ({
      dow: num(row.dow),
      hour: num(row.hour),
      parts: num(row.parts),
      unassigned: num(row.unassigned),
      assignMedMin: maybeNum(row.assign_med_min),
    })),
    unassigned: list(root.unassigned).map((row) => {
      const vendor = nameOf(row.vendor);
      return {
        orderCode: text(row.order_code),
        partId: text(row.part_id),
        status: text(row.status),
        vendorAr: vendor.ar,
        vendorEn: vendor.en,
        rider: maybeText(row.rider),
        ageMin: row.age_min === null || row.age_min === undefined ? null : num(row.age_min),
      };
    }),
  };
}

export function parseStuckOrders(json: unknown): StuckOrders {
  const root = record(json);
  return {
    asOf: text(root.as_of),
    rows: list(root.rows).map((row) => {
      const vendor = nameOf(row.vendor);
      return {
        orderCode: text(row.order_code),
        partId: text(row.part_id),
        status: text(row.status),
        ageMin: num(row.age_min),
        stuckOverMin: num(row.stuck_over_min),
        waitingOn: waitingOn(row.waiting_on),
        vendorAr: vendor.ar,
        vendorEn: vendor.en,
        rider: maybeText(row.rider),
        alertFiredAt: maybeText(row.alert_fired_at),
      };
    }),
  };
}

/** Demand rows worth showing: the hours where orders actually came in. */
export function busiestHours(rows: DispatchHourRow[], limit: number): DispatchHourRow[] {
  return [...rows].sort((a, b) => b.parts - a.parts || a.dow - b.dow || a.hour - b.hour).slice(0, limit);
}

/** Rows in weekday then hour order, the way the week reads. */
export function weekOrder(rows: DispatchHourRow[]): DispatchHourRow[] {
  return [...rows].sort((a, b) => a.dow - b.dow || a.hour - b.hour);
}

/** Riders online is a figure this board cannot know yet: the app writes shifts
 *  from 0188 on, keeps no history of the online flag, and nothing here reads
 *  either. It is either a number or nothing at all, and nothing is shown as a
 *  dash, never as a zero that would read as a shortage. */
export type RidersSupply = { known: true; value: number } | { known: false };

export function ridersSupply(gaps: DispatchGaps): RidersSupply {
  return gaps.ridersAvailable === null
    ? { known: false }
    : { known: true, value: gaps.ridersAvailable };
}

/** The plain line that says what the dash is missing, shown only while it is
 *  unknown: a figure with a value needs no excuse under it. */
export function ridersNoteKey(gaps: DispatchGaps): 'admin.dispatch.ridersWhy' | null {
  return gaps.ridersAvailable === null ? 'admin.dispatch.ridersWhy' : null;
}
