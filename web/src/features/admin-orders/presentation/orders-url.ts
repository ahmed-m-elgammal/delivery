// The filters an orders link can carry, read back from the address bar. A link
// from another screen (components/ui/admin-links.ts) writes these names; this
// reads them. Anything unrecognised is dropped rather than shown as a filter
// that would quietly hide rows.
import { MAX_QUERY_LENGTH, NO_SEARCH, type OrdersSearch } from '../domain/orders-search.ts';

/** A Cairo day as the URL writes it. */
const DAY = /^\d{4}-\d{2}-\d{2}$/;

export interface OrdersFromUrl {
  search: OrdersSearch;
  /** A status code from status_steps, or null for every status. */
  statusCode: string | null;
  /** Only the orders waiting on a confirmation call (0201). */
  held: boolean;
  /** The link carried a filter this screen could not read, so it was dropped. */
  dropped: boolean;
}

export function ordersFromUrl(locationSearch: string): OrdersFromUrl {
  const params = new URLSearchParams(locationSearch);
  const day = (name: string): string => {
    const value = (params.get(name) ?? '').trim();
    return DAY.test(value) ? value : '';
  };
  const fulfilment = params.get('fulfilment');
  const status = (params.get('status') ?? '').trim();
  const held = (params.get('held') ?? '').trim();
  const query = (params.get('q') ?? '').trim();
  const given = (name: string): boolean => (params.get(name) ?? '').trim() !== '';
  const dropped =
    (given('from') && day('from') === '') ||
    (given('to') && day('to') === '') ||
    (given('fulfilment') && fulfilment !== 'delivery' && fulfilment !== 'pickup') ||
    // a held link carries 1; anything else it might carry is not a filter this
    // screen can honour, so it is dropped rather than guessed at
    (given('held') && held !== '1' && held !== '0') ||
    // the server refuses more than this, so the link's own text is cut here and
    // the screen says the search was changed rather than searching something
    // the link never asked for
    query.length > MAX_QUERY_LENGTH;
  return {
    search: {
      from: day('from'),
      to: day('to'),
      fulfilment: fulfilment === 'delivery' || fulfilment === 'pickup' ? fulfilment : null,
      query: query.slice(0, MAX_QUERY_LENGTH),
    },
    statusCode: status === '' ? null : status,
    held: held === '1',
    dropped,
  };
}

/** True when a link set anything at all, so a plain visit asks for nothing extra. */
export function urlNarrowsOrders(read: OrdersFromUrl): boolean {
  const { search, statusCode, held } = read;
  return (
    statusCode !== null ||
    held ||
    search.from !== NO_SEARCH.from ||
    search.to !== NO_SEARCH.to ||
    search.fulfilment !== null ||
    search.query !== ''
  );
}
