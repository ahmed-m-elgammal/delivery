// Links between admin screens: a figure on one screen opens the orders list
// already narrowed to the rows behind it. The orders screen reads these same
// names back out of the URL (features/admin-orders/presentation/orders-url.ts),
// so the two halves stay in one place.
export interface OrdersLink {
  /** First Cairo day, YYYY-MM-DD. */
  from?: string;
  /** Last Cairo day, inclusive, YYYY-MM-DD. */
  to?: string;
  fulfilment?: 'delivery' | 'pickup';
  /** Text found in the order number, the customer's name or the phone. */
  q?: string;
  /** A status code from status_steps. */
  status?: string;
  /** Only the orders waiting on a confirmation call (0201). */
  held?: boolean;
}

const PARAM: Record<keyof OrdersLink, string> = {
  from: 'from',
  to: 'to',
  fulfilment: 'fulfilment',
  q: 'q',
  status: 'status',
  held: 'held',
};

/** The orders list, narrowed to what the link names. Empty parts are left out. */
export function ordersHref(link: OrdersLink): string {
  const params = new URLSearchParams();
  for (const key of Object.keys(PARAM) as Array<keyof OrdersLink>) {
    const value = link[key];
    // a held link says '1', and only when it is on: a figure that is not about
    // held orders must not send the reader to a list filtered to them
    if (typeof value === 'boolean') {
      if (value) params.set(PARAM[key], '1');
      continue;
    }
    if (value !== undefined && value !== '') params.set(PARAM[key], value);
  }
  const query = params.toString();
  // trailingSlash is on in next.config: the static build serves /admin/orders/
  return query === '' ? '/admin/orders/' : `/admin/orders/?${query}`;
}

/**
 * The riders screen, narrowed to one rider. The trail names a rider by the id it
 * recorded and nothing else (no name is stored on an audit row), so the link
 * carries the id and the riders list filters on it. The screen reads `q` back
 * out of the address bar the same way the orders list reads its own filters.
 */
export function ridersHref(riderId: string): string {
  return `/admin/riders/?q=${encodeURIComponent(riderId)}`;
}
