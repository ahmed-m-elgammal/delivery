// Search and filters for the admin orders list: a period of Cairo days (both
// ends inclusive), delivery or pickup, and text found in the order number,
// the customer's name or the phone on the order. The server does the same in
// admin_orders_search (0071); this is the demo data's copy of it.
import { cairoToday } from '../../orders/domain/history.ts';
import type { AdminOrderRow } from './orders.ts';

export interface OrdersSearch {
  /** First Cairo day, YYYY-MM-DD, or empty. */
  from: string;
  /** Last Cairo day, inclusive, or empty. */
  to: string;
  fulfilment: 'delivery' | 'pickup' | null;
  query: string;
}

export const NO_SEARCH: OrdersSearch = { from: '', to: '', fulfilment: null, query: '' };
/** The server refuses longer text. */
export const MAX_QUERY_LENGTH = 64;

/**
 * The characters people actually paste for an order number. The app shows
 * "Order #MK-000123", so a leading "#" is stripped before the text is matched
 * or sent, the way the vendor's history filter already does it
 * (features/orders/domain/history-filter.ts). Without this, pasting the exact
 * string the app shows matched nothing: the server's number branch wants
 * ^mk-[0-9]{1,18}$ and its legacy path does not carry the "#" either.
 */
export function normalizeQuery(text: string): string {
  return text.trim().replace(/^#\s*/, '');
}

export function isSearching(search: OrdersSearch): boolean {
  return (
    search.from !== '' ||
    search.to !== '' ||
    search.fulfilment !== null ||
    normalizeQuery(search.query) !== ''
  );
}

/** True when the period reads backwards, which the server refuses. */
export function periodReversed(search: OrdersSearch): boolean {
  return search.from !== '' && search.to !== '' && search.from > search.to;
}

export function matchesSearch(row: AdminOrderRow, search: OrdersSearch): boolean {
  if (search.fulfilment !== null && row.fulfilment !== search.fulfilment) return false;
  if (search.from !== '' || search.to !== '') {
    const day = cairoToday(Date.parse(row.placedAt));
    if (search.from !== '' && day < search.from) return false;
    if (search.to !== '' && day > search.to) return false;
  }
  const query = normalizeQuery(search.query).toLowerCase();
  if (query === '') return true;
  return [row.code, row.customer.name, row.customer.phone].some((text) =>
    text.toLowerCase().includes(query),
  );
}
