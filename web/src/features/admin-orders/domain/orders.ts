// Admin orders list. Read-only history, newest first, read a page at a time
// with a keyset cursor (docs/dashboard-realtime.md rule 6): never a full table
// read. The live board with manual rider assignment is tasks.md 3.2.
//
// Status is data, not code (AGENTS.md rule 6): the steps, their order and the
// customer text key come from the status config table, so the list asks the
// repository for them instead of keeping its own list of codes.

export type StatusTone = 'neutral' | 'primary' | 'success' | 'warning' | 'error';

/** One step of the status config: code, the text key to show, and its tone. */
export interface OrderStatusStep {
  code: string;
  labelKey: string;
  tone: StatusTone;
}

export interface AdminOrderRow {
  id: string;
  /** Order code, read out to support. Stays Latin in both languages. */
  code: string;
  /** ISO timestamp the order was placed. */
  placedAt: string;
  statusCode: string;
  vendorNamesAr: string[];
  vendorNamesEn: string[];
  fulfilment: 'delivery' | 'pickup';
  /** What the customer pays, in integer piasters. */
  totalPiasters: number;
  /** A flagged customer's order waits for a confirmation call. */
  needsConfirmationCall: boolean;
}

export interface OrdersPageQuery {
  /** A status code, or null for every status. */
  statusCode: string | null;
  /** Cursor from the previous page, null for the first. */
  cursor: string | null;
  size: number;
}

export interface OrdersPage {
  rows: AdminOrderRow[];
  /** Null when this was the last page. */
  nextCursor: string | null;
}

export const ORDERS_PAGE_SIZE = 5;

const cursorOf = (row: AdminOrderRow) => `${row.placedAt}|${row.id}`;

/** Newest first, ties broken by id so the order is total. */
export function compareNewestFirst(a: AdminOrderRow, b: AdminOrderRow): number {
  if (a.placedAt !== b.placedAt) return a.placedAt < b.placedAt ? 1 : -1;
  return a.id < b.id ? 1 : a.id > b.id ? -1 : 0;
}

/** The page the server returns for a query, over rows it holds. */
export function pageOf(rows: AdminOrderRow[], query: OrdersPageQuery): OrdersPage {
  const sorted = rows
    .filter((row) => query.statusCode === null || row.statusCode === query.statusCode)
    .sort(compareNewestFirst);
  const start = query.cursor === null ? 0 : sorted.findIndex((row) => cursorOf(row) === query.cursor) + 1;
  const page = sorted.slice(start, start + query.size);
  const last = page[page.length - 1];
  const hasMore = last !== undefined && start + query.size < sorted.length;
  return { rows: page, nextCursor: hasMore && last ? cursorOf(last) : null };
}

/** Vendor names for a row, joined by the locale's separator. */
export function vendorLabel(row: AdminOrderRow, locale: 'ar' | 'en'): string {
  return (locale === 'ar' ? row.vendorNamesAr : row.vendorNamesEn).join(locale === 'ar' ? '، ' : ', ');
}
