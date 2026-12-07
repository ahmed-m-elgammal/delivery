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
}

const PARAM: Record<keyof OrdersLink, string> = {
  from: 'from',
  to: 'to',
  fulfilment: 'fulfilment',
  q: 'q',
  status: 'status',
};

/** The orders list, narrowed to what the link names. Empty parts are left out. */
export function ordersHref(link: OrdersLink): string {
  const params = new URLSearchParams();
  for (const key of Object.keys(PARAM) as Array<keyof OrdersLink>) {
    const value = link[key];
    if (value !== undefined && value !== '') params.set(PARAM[key], value);
  }
  const query = params.toString();
  // trailingSlash is on in next.config: the static build serves /admin/orders/
  return query === '' ? '/admin/orders/' : `/admin/orders/?${query}`;
}
