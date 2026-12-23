// Removing a shop: the confirmation the admin has to type, and the refusals the
// screen words.
//
// The refusal that matters most is the one that keeps order history: a shop with
// an order is not removed, and the console offers Suspend in its place. A promo
// code and a linked rider are refused for the same reason - one is money that
// was promised, the other is another person's setup - and each says which it is,
// because "it could not be removed" tells an admin nothing to do next.

export type RemovalFailure =
  | 'hasOrders'
  | 'hasPromos'
  | 'hasRiders'
  | 'notAllowed'
  | 'notFound'
  | 'failed';

export class RemovalError extends Error {
  readonly code: RemovalFailure;
  constructor(code: RemovalFailure) {
    super(`vendor_removal:${code}`);
    this.code = code;
  }
}

/** What the remove-vendor function answers when the shop is gone. */
export interface RemovalOutcome {
  /** The shop logins that were deleted with it. */
  loginsRemoved: string[];
  /** A login that stayed: it still runs another shop, or the delete failed. */
  loginsKept: string[];
}

/** The function's own error codes, as the sentence the sheet shows. */
export function removalFailureFor(code: string): RemovalFailure {
  if (code === 'has_orders') return 'hasOrders';
  if (code === 'has_promos') return 'hasPromos';
  if (code === 'has_riders') return 'hasRiders';
  if (code === 'not_admin') return 'notAllowed';
  if (code === 'vendor_not_found') return 'notFound';
  return 'failed';
}

/** Fold the letters people mix in Arabic, and the case of a Latin name. */
function fold(text: string): string {
  return text
    .trim()
    .toLowerCase()
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي')
    .replace(/\s+/g, ' ');
}

/**
 * Whether what the admin typed is the shop's name. The name the sheet states is
 * the one on screen, in the console's language; the other language is accepted
 * too, because an admin who reads the shop as "Pizza Corner" should not have to
 * type its Arabic name to be allowed to remove it.
 */
export function confirmsRemoval(typed: string, name: string, otherName = ''): boolean {
  const answer = fold(typed);
  if (answer === '') return false;
  return answer === fold(name) || (otherName !== '' && answer === fold(otherName));
}
