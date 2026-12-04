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

export function isSearching(search: OrdersSearch): boolean {
  return (
    search.from !== '' || search.to !== '' || search.fulfilment !== null || search.query.trim() !== ''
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
  const query = search.query.trim().toLowerCase();
  if (query === '') return true;
  return [row.code, row.customer.name, row.customer.phone].some((text) =>
    text.toLowerCase().includes(query),
  );
}
