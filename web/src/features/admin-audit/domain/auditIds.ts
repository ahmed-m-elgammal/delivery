// How an id reads on the trail: an order as its code, a part as its first
// characters. Both are display forms of an id, never a second source of truth.

// The order's code is NOT here on purpose. It used to be: 'MK-' plus the first
// six id characters, which is order_code's body before 0134 and
// order_code_legacy's body now - so the trail printed a code that no other
// screen uses. order_code is defined by 0134 ('MK-' || lpad(order_no, 6, '0'))
// and the server puts the answer on the audit row (0219), so this side prints
// what it is given and there is nothing left to drift.

/** A part has no code of its own; its first eight characters tell two apart. */
export function shortId(id: string): string {
  return id.length > 8 ? id.slice(0, 8) : id;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** True for a database uuid, so a value that is already readable is left alone. */
export function isId(value: unknown): value is string {
  return typeof value === 'string' && UUID.test(value);
}

/**
 * An id as a person reads it: the order as the code the server resolved for this
 * row (0219), a part as its first characters. The full part id is already on the
 * row, and the order's code is never rebuilt here - that is how the trail ended
 * up printing order_code_legacy's rule after 0134 replaced it.
 */
export function idShown(key: string, id: string, orderCode?: string | null): string {
  if (key === 'order_id' && orderCode) return orderCode;
  return shortId(id);
}
