// How an id reads on the trail: an order as its code, a part as its first
// characters. Both are display forms of an id, never a second source of truth.

/**
 * The order's display code, from its id alone.
 *
 * order_code (0053:20-23) is immutable and reads the first six characters of
 * the id: 'MK-' plus them in upper case. The trail stores ids and no codes, so
 * this is the same rule written once on this side rather than a read per row.
 * If the server's format ever changes, this is the line to change with it.
 */
export function orderCode(orderId: string): string {
  const bare = orderId.replace(/-/g, '');
  if (bare.length < 6) return orderId;
  return `MK-${bare.slice(0, 6).toUpperCase()}`;
}

/** A part has no code of its own; its first eight characters tell two apart. */
export function shortId(id: string): string {
  return id.length > 8 ? id.slice(0, 8) : id;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** True for a database uuid, so a value that is already readable is left alone. */
export function isId(value: unknown): value is string {
  return typeof value === 'string' && UUID.test(value);
}
