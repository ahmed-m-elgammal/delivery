// The day's history and its reconcile, mapped from vendor_order_history (0058).
// Pure, so a node test runs it without a browser.
import type { DeliveryMode, Fulfilment, OrderStatus } from './types';

export interface RawHistoryRow {
  part_id: string;
  number: string;
  status: string;
  fulfilment: string;
  delivery_mode: string | null;
  total_piasters: number | string;
  placed_at: string;
  closed_at: string | null;
  item_count: number | string;
  customer_name: string | null;
  /** The order's note (0233), null when the customer wrote none. */
  note?: string | null;
  cash_holder: string;
}

export interface RawHistoryTotals {
  orders: number | string;
  sold_piasters: number | string;
  open_piasters: number | string;
  collected_piasters: number | string;
  pickup_piasters: number | string;
  own_rider_piasters: number | string;
  platform_piasters: number | string;
  lost_piasters: number | string;
  cancelled: number | string;
  rejected: number | string;
}

export interface RawHistory {
  day: string;
  orders: RawHistoryRow[] | null;
  totals: RawHistoryTotals;
  server_time: string;
}

/** A row's own state, which is richer than the four board columns. */
export type HistoryState = OrderStatus | 'done' | 'lost';

export interface HistoryRow {
  partId: string;
  number: string;
  statusCode: string;
  state: HistoryState;
  fulfilment: Fulfilment;
  deliveryMode: DeliveryMode | null;
  totalPiasters: number;
  placedAt: string;
  closedAt: string | null;
  itemCount: number;
  customerName: string | null;
  /**
   * What the customer asked for, kept on the row after the order closed so a
   * complaint about this morning's order can be read back from the day view.
   */
  note: string | null;
  /** Who ends up with the cash: the branch itself or a platform rider. */
  cashHolder: 'vendor' | 'rider';
}

export interface DayTotals {
  orders: number;
  soldPiasters: number;
  openPiasters: number;
  collectedPiasters: number;
  pickupPiasters: number;
  ownRiderPiasters: number;
  platformPiasters: number;
  lostPiasters: number;
  cancelled: number;
  rejected: number;
}

export interface OrderDay {
  day: string;
  rows: HistoryRow[];
  totals: DayTotals;
  serverTime: string;
}

const num = (value: number | string | null | undefined): number => Number(value ?? 0);

export function historyState(code: string): HistoryState {
  if (code === 'delivered' || code === 'collected') return 'done';
  // a refused part is lost money in the same sense a cancel is: nobody bought
  // it, and the vendor is paid out of the refusal (0212). It used to fall
  // through to 'preparing' and read as still cooking.
  if (code === 'cancelled' || code === 'rejected' || code === 'refused') return 'lost';
  if (code === 'placed') return 'new';
  if (code === 'ready' || code === 'ready_for_pickup') return 'ready';
  if (code === 'picked_up' || code === 'on_the_way') return 'out';
  return 'preparing';
}

export function parseHistory(raw: RawHistory): OrderDay {
  const rows: HistoryRow[] = (raw.orders ?? []).map((row) => ({
    partId: row.part_id,
    number: row.number,
    statusCode: row.status,
    state: historyState(row.status),
    fulfilment: row.fulfilment === 'pickup' ? 'pickup' : 'delivery',
    deliveryMode:
      row.delivery_mode === 'own_riders' || row.delivery_mode === 'platform_riders'
        ? row.delivery_mode
        : null,
    totalPiasters: num(row.total_piasters),
    placedAt: row.placed_at,
    closedAt: row.closed_at,
    itemCount: num(row.item_count),
    customerName: row.customer_name?.trim() || null,
    note: row.note?.trim() || null,
    cashHolder: row.cash_holder === 'vendor' ? 'vendor' : 'rider',
  }));
  return {
    day: raw.day,
    rows,
    totals: {
      orders: num(raw.totals.orders),
      soldPiasters: num(raw.totals.sold_piasters),
      openPiasters: num(raw.totals.open_piasters),
      collectedPiasters: num(raw.totals.collected_piasters),
      pickupPiasters: num(raw.totals.pickup_piasters),
      ownRiderPiasters: num(raw.totals.own_rider_piasters),
      platformPiasters: num(raw.totals.platform_piasters),
      lostPiasters: num(raw.totals.lost_piasters),
      cancelled: num(raw.totals.cancelled),
      rejected: num(raw.totals.rejected),
    },
    serverTime: raw.server_time,
  };
}

/**
 * The cash the branch itself took today: pickup orders paid at the counter and
 * the parts its own riders delivered. A platform rider's cash is never the
 * branch's to count.
 */
export function cashAtBranch(totals: DayTotals): number {
  return totals.pickupPiasters + totals.ownRiderPiasters;
}

/**
 * Today in Cairo, whatever clock the device runs on. en-CA formats a date as
 * YYYY-MM-DD, which is the day string the server reads.
 */
export function cairoToday(nowMs: number): string {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Africa/Cairo',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date(nowMs));
}

/** 'YYYY-MM-DD' moved by whole days, in the calendar the string already is. */
export function shiftDay(day: string, deltaDays: number): string {
  const [year, month, date] = day.split('-').map(Number);
  const shifted = new Date(Date.UTC(year, month - 1, date + deltaDays, 12));
  return shifted.toISOString().slice(0, 10);
}
