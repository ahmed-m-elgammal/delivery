// What a refused wallet call means, in words the dictionaries own.
//
// The server answers with a PostgREST error whose message carries the rule that
// stopped it, so the mapping is on the message, not on a guessed HTTP shape. It
// lives here rather than in wallet.ts because the order of its arms is the whole
// function, and because a module that says what a refusal means is not the
// module that parses a row.

export type WalletFailure =
  | 'unavailable'
  | 'adminOnly'
  | 'notFound'
  | 'alreadyDecided'
  | 'orderPaid'
  | 'noReason'
  | 'notDismissed'
  | 'noPhone'
  | 'noAmount'
  /** the transfer was refunded to the customer's balance: it cannot pay now */
  | 'paidBack'
  /** the order is already settled, so a transfer cannot pay it */
  | 'settled'
  /** the order died, so the money is a refund to arrange rather than a payment */
  | 'orderCancelled'
  /** the transfer is for another amount than the order */
  | 'amountDiffers'
  /** nothing is owed any more: the refund was handed back, or the row is stale */
  | 'nothingOwed'
  | 'unknown';

/** A refusal, and the one fact the server sometimes puts in it: a date. */
export interface WalletRefusal {
  key: WalletFailure;
  /** the date named in the server's sentence, when there is one */
  detail: string | null;
}

/**
 * The date a "paid back" refusal names, taken from the server's own sentence
 * ("... paid back to the customer on 21 Dec 2026, so it cannot pay an order").
 * The original case is read, not the lowered copy, because the date is shown to
 * a person. No date means no date: the screen has a sentence for that too.
 */
function paidBackDate(raw: string): string | null {
  const found = /paid back[^,]*? on ([^,]+?)(?:,\s*so\b|$)/i.exec(raw);
  return found ? found[1].trim() : null;
}

/**
 * A refused call, as a key the dictionaries own plus the date when the server
 * gave one.
 *
 * The order of these arms is the whole point of the function: the specific
 * phrases come first, because several of them contain a general one. "already
 * paid back" contains "already paid", "already been settled" contains "already",
 * and the first match wins - which is how a refunded transfer came to be
 * reported as an order that was already paid.
 */
export function walletRefusalFor(error: { message?: string; code?: string } | null): WalletRefusal {
  const raw = error?.message ?? '';
  const message = raw.toLowerCase();
  if (message === '' || message === 'unavailable') return { key: 'unavailable', detail: null };
  // refunded to the customer's balance: the one case where he needs the date
  if (message.includes('paid back')) return { key: 'paidBack', detail: paidBackDate(raw) };
  if (message.includes('already been settled')) return { key: 'settled', detail: null };
  if (message.includes('already paid')) return { key: 'orderPaid', detail: null };
  // the order's own words, not any "cancelled": a cancelled withdrawal request is
  // a different sentence and gets its own arm when that screen lands here
  if (message.includes('order was cancelled') || message.includes('order is cancelled')) {
    return { key: 'orderCancelled', detail: null };
  }
  if (message.includes('piasters and the order is')) return { key: 'amountDiffers', detail: null };
  if (message.includes('admin only') || message.includes('not your order')) {
    return { key: 'adminOnly', detail: null };
  }
  if (message.includes('not found')) return { key: 'notFound', detail: null };
  if (message.includes('not dismissed')) return { key: 'notDismissed', detail: null };
  if (message.includes('no phone')) return { key: 'noPhone', detail: null };
  if (message.includes('no amount')) return { key: 'noAmount', detail: null };
  // a refund somebody already cleared: the row on screen is behind the server,
  // and saying "unknown" would leave the admin clicking the same button
  if (message.includes('nothing is owed')) return { key: 'nothingOwed', detail: null };
  if (message.includes('already')) return { key: 'alreadyDecided', detail: null };
  if (message.includes('say why')) return { key: 'noReason', detail: null };
  return { key: 'unknown', detail: null };
}

/** The key alone, for the callers that do not show the date. */
export function walletFailureFor(error: { message?: string; code?: string } | null): WalletFailure {
  return walletRefusalFor(error).key;
}

/** A refusal on its way up from the repository, carrying what the screen needs. */
export class WalletRefusalError extends Error {
  readonly refusal: WalletRefusal;

  constructor(refusal: WalletRefusal) {
    super(refusal.key);
    this.name = 'WalletRefusalError';
    this.refusal = refusal;
  }
}

/** Whatever came out of a call, as a refusal the screen can draw. */
export function refusalOf(error: unknown): WalletRefusal {
  if (error instanceof WalletRefusalError) return error.refusal;
  return walletRefusalFor((error as { message?: string } | null) ?? null);
}
