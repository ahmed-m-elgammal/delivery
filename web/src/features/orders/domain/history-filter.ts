// Search and filters for the vendor's order history, applied to the rows the
// server already sent. A week is seven Cairo days read one by one (the server
// answers one day per call), merged here into one list and one set of totals.
import { shiftDay, type DayTotals, type HistoryRow, type OrderDay } from './history.ts';

export type HistoryPeriod = 'day' | 'week';
export type HistoryStatusFilter = 'all' | 'open' | 'done' | 'lost';
export type HistoryKindFilter = 'all' | 'delivery' | 'pickup';

export interface HistoryFilter {
  status: HistoryStatusFilter;
  kind: HistoryKindFilter;
  /** Order number or customer name, any case. */
  query: string;
}

export const EMPTY_FILTER: HistoryFilter = { status: 'all', kind: 'all', query: '' };
export const WEEK_DAYS = 7;

export function isFiltering(filter: HistoryFilter): boolean {
  return filter.status !== 'all' || filter.kind !== 'all' || filter.query.trim() !== '';
}

/** Keeps the characters people type for an order number: "#mk-000" finds MK-000123. */
function normalize(text: string): string {
  return text.trim().toLowerCase().replace(/^#/, '');
}

export function filterRows(rows: HistoryRow[], filter: HistoryFilter): HistoryRow[] {
  const query = normalize(filter.query);
  return rows.filter((row) => {
    if (filter.kind !== 'all' && row.fulfilment !== filter.kind) return false;
    if (filter.status === 'done' && row.state !== 'done') return false;
    if (filter.status === 'lost' && row.state !== 'lost') return false;
    if (filter.status === 'open' && (row.state === 'done' || row.state === 'lost')) return false;
    if (query === '') return true;
    return (
      row.number.toLowerCase().includes(query) ||
      (row.customerName ?? '').toLowerCase().includes(query)
    );
  });
}

const ZERO: DayTotals = {
  orders: 0,
  soldPiasters: 0,
  openPiasters: 0,
  collectedPiasters: 0,
  pickupPiasters: 0,
  ownRiderPiasters: 0,
  platformPiasters: 0,
  lostPiasters: 0,
  cancelled: 0,
  rejected: 0,
};

/** The days of a window ending on `last`, oldest first. */
export function windowDays(last: string, period: HistoryPeriod): string[] {
  const count = period === 'week' ? WEEK_DAYS : 1;
  return Array.from({ length: count }, (_, i) => shiftDay(last, i - (count - 1)));
}

/** Days read separately become one list (newest first) and summed totals. */
export function mergeDays(days: OrderDay[], last: string): OrderDay {
  const totals = { ...ZERO };
  for (const day of days) {
    for (const key of Object.keys(ZERO) as (keyof DayTotals)[]) totals[key] += day.totals[key];
  }
  const rows = days
    .flatMap((day) => day.rows)
    .sort((a, b) => b.placedAt.localeCompare(a.placedAt) || b.partId.localeCompare(a.partId));
  return { day: last, rows, totals, serverTime: days[days.length - 1]?.serverTime ?? '' };
}
