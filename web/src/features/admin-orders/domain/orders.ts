// Admin orders list. Read-only history, newest first, read a page at a time
// with a keyset cursor (docs/dashboard-realtime.md rule 6): never a full table
// read. Each row carries what the order card needs to run a delivery from it:
// customer, address, rider, items and money. The live board uses the same row.
//
// Status is data, not code (AGENTS.md rule 6): the steps, their order and the
// customer text key come from the status config table, so the list asks the
// repository for them instead of keeping its own list of codes.
import { NO_SEARCH, isSearching, matchesSearch, type OrdersSearch } from './orders-search.ts';

export type StatusTone = 'neutral' | 'primary' | 'success' | 'warning' | 'error';

/** One step of the status config: code, the text key to show, its tone, and whether it ends the order. */
export interface OrderStatusStep {
  code: string;
  labelKey: string;
  tone: StatusTone;
  /** True for steps after which nothing more happens (delivered, cancelled). */
  isFinal: boolean;
}

export interface OrderPerson {
  name: string;
  /** Digits with an optional leading +, as stored. */
  phone: string;
}

export interface OrderItemPreview {
  nameAr: string;
  nameEn: string;
  quantity: number;
  /** What the customer wrote about this line (order_items.note), null when nothing. */
  note?: string | null;
}

export interface AdminOrderRow {
  id: string;
  /** Order code, read out to support. Stays Latin in both languages. */
  code: string;
  /** ISO timestamp the order was placed. */
  placedAt: string;
  statusCode: string;
  /**
   * Some part of this order is a ready delivery part on platform riders with
   * nobody assigned (0102's definition, from admin_order_json). The order's own
   * status cannot say it: a two-part order with one ready and one cooking
   * derives to preparing, and the ready part would go unmentioned.
   *
   * Undefined means the server did not say, which is what a web build running
   * ahead of 0102 sees. That is not the same as false, so the card falls back
   * to its old own condition only when the field is missing.
   */
  waitingForRider?: boolean;
  /**
   * Some open bag of this order is already picked up or on the way, so the rider
   * cannot be changed (rules-v1 Q52: the reassignment stops at pickup, and the
   * server refuses the whole call - 0374). `statusCode` cannot say it: it is the
   * earliest open bag, so a bag at ready beside a bag in a rider's hands reads
   * 'ready'.
   *
   * Undefined means the server did not say, which is what a web build running
   * ahead of 0374 sees. That is not the same as false, so [canAssign] only stops
   * offering the change when the field is true; the server still refuses it.
   */
  anyBagPickedUp?: boolean;
  /**
   * Why the order was cancelled, as the admin typed it (orders.cancel_reason).
   * Free text, not localized; '' when nobody gave a reason, which is the case
   * for every customer's own cancel.
   */
  cancelReason: string;
  /**
   * The customer's request for the whole order (orders.note, 0232), read
   * through admin_order_json. Null when they wrote none, and undefined from a
   * server that has not had 0233 applied yet.
   */
  note?: string | null;
  vendorNamesAr: string[];
  vendorNamesEn: string[];
  fulfilment: 'delivery' | 'pickup';
  /** Who carries it: Marketak's riders, or the vendor's own (rules-v1, own-rider vendors). */
  deliveryMode: 'platform_riders' | 'own_riders';
  /** What the customer pays, in integer piasters. The total after any discount. */
  totalPiasters: number;
  /** What the order took off, in integer piasters; 0 when nothing did. */
  discountPiasters: number;
  /** The promo code the customer used, '' when the order used none. */
  promoCode: string;
  /** Cash on delivery is the only payment method in v1 (AGENTS.md rule 6). */
  paymentMethod: 'cash';
  /** Total quantity of items, and the first lines for the card. */
  itemCount: number;
  itemPreview: OrderItemPreview[];
  customer: OrderPerson;
  addressLine: string;
  /** Pin the customer dropped; drives the directions link. Null for pickup. */
  location: { lat: number; lon: number } | null;
  /** The assigned rider, or null while nobody has the order. */
  rider: OrderPerson | null;
  /** A flagged customer's order waits for a confirmation call. */
  needsConfirmationCall: boolean;
}

export interface OrdersPageQuery {
  /** A status code, or null for every status. */
  statusCode: string | null;
  /** Only the orders waiting on a confirmation call, when set (0201). */
  held?: boolean;
  /** Cursor from the previous page, null for the first. */
  cursor: string | null;
  size: number;
  /** Period, kind and text filters; left out or empty means none. */
  search?: OrdersSearch;
}

export interface OrdersPage {
  rows: AdminOrderRow[];
  /** Null when this was the last page. */
  nextCursor: string | null;
  /**
   * How many rows the filter matched, on the first page only, or null when the
   * server did not say (the unfiltered page read has no count).
   */
  total: number | null;
}

export const ORDERS_PAGE_SIZE = 5;

const cursorOf = (row: AdminOrderRow) => `${row.placedAt}|${row.id}`;

/** Newest first, ties broken by id so the order is total. */
export function compareNewestFirst(a: AdminOrderRow, b: AdminOrderRow): number {
  if (a.placedAt !== b.placedAt) return a.placedAt < b.placedAt ? 1 : -1;
  return a.id < b.id ? 1 : a.id > b.id ? -1 : 0;
}

/**
 * The page the server returns for a query, over rows it holds. The cursor is a
 * position (placed_at, id), not a row to find: rows after it are the ones
 * strictly older, so a row that changed or left the filter since the last page
 * never restarts the list or repeats a page. A cursor that cannot be read
 * returns an empty page.
 */
export function pageOf(rows: AdminOrderRow[], query: OrdersPageQuery): OrdersPage {
  const sorted = rows
    .filter((row) => query.statusCode === null || row.statusCode === query.statusCode)
    .filter((row) => !query.held || row.needsConfirmationCall)
    .filter((row) => matchesSearch(row, query.search ?? NO_SEARCH))
    .sort(compareNewestFirst);
  let rest = sorted;
  if (query.cursor !== null) {
    const split = query.cursor.indexOf('|');
    if (split < 0) return { rows: [], nextCursor: null, total: null };
    const at = query.cursor.slice(0, split);
    const id = query.cursor.slice(split + 1);
    rest = sorted.filter((row) => row.placedAt < at || (row.placedAt === at && row.id < id));
  }
  const page = rest.slice(0, query.size);
  const last = page[page.length - 1];
  const hasMore = last !== undefined && rest.length > query.size;
  // the server sends a total only on a narrowed first page (0136): the default
  // visit takes no count, so the demo must not show one either, or the screen
  // Ali looks at in the demo is not the one that ships
  const narrowed =
    query.statusCode !== null || query.held === true || isSearching(query.search ?? NO_SEARCH);
  const total = narrowed && query.cursor === null ? sorted.length : null;
  return { rows: page, nextCursor: hasMore && last ? cursorOf(last) : null, total };
}

/** Vendor names for a row, joined by the locale's separator. */
export function vendorLabel(row: AdminOrderRow, locale: 'ar' | 'en'): string {
  return (locale === 'ar' ? row.vendorNamesAr : row.vendorNamesEn).join(locale === 'ar' ? '، ' : ', ');
}

export interface Elapsed {
  hours: number;
  minutes: number;
}

export function splitElapsed(totalMinutes: number): Elapsed {
  const safe = Math.max(0, Math.floor(totalMinutes));
  return { hours: Math.floor(safe / 60), minutes: safe % 60 };
}
