// The money and rider functions (migration 0059) raise P0001 with the message
// 'admin_money:<code>'. This turns that into one typed reason the screens can
// show in plain words. Anything else is 'failed'.
export type MoneyFailure =
  | 'notAdmin'
  | 'notSignedIn'
  | 'notYourVendor'
  | 'invalidAmount'
  | 'exceedsBalance'
  | 'noAccount'
  | 'userNotFound'
  | 'invalidEmail'
  | 'vendorNotFound'
  | 'notARider'
  | 'useRestore'
  | 'requestChanged'
  | 'nothingOwed'
  | 'invalidMethod'
  /** A read that did not answer. Its own reason, so it never talks about a change. */
  | 'load'
  | 'failed';

const CODES: Record<string, MoneyFailure> = {
  not_admin: 'notAdmin',
  not_signed_in: 'notSignedIn',
  not_your_vendor: 'notYourVendor',
  invalid_amount: 'invalidAmount',
  exceeds_balance: 'exceedsBalance',
  no_account: 'noAccount',
  user_not_found: 'userNotFound',
  invalid_email: 'invalidEmail',
  vendor_not_found: 'vendorNotFound',
  not_a_rider: 'notARider',
  // 0185: Add Rider cannot override a refusal or a revoke
  use_restore: 'useRestore',
  // 0178: the queue decision no longer matches the request on screen
  request_changed: 'requestChanged',
  // 0103, the payout direction
  nothing_owed: 'nothingOwed',
  invalid_method: 'invalidMethod',
};

export class MoneyError extends Error {
  readonly failure: MoneyFailure;
  constructor(failure: MoneyFailure) {
    super(failure);
    this.failure = failure;
  }
}

export function failureOf(error: { code?: string; message?: string } | null | undefined): MoneyFailure {
  const match = /admin_money:(\w+)/.exec(error?.message ?? '');
  if (match?.[1] && CODES[match[1]]) return CODES[match[1]] as MoneyFailure;
  if (error?.code === '42501') return 'notAdmin';
  return 'failed';
}

/** Reasons a repository reports, as a thrown error. */
export function fail(error: { code?: string; message?: string }): never {
  throw new MoneyError(failureOf(error));
}

/** A refusal for want of a session or a permission is never "may be out of date". */
export function isNotAllowedFailure(failure: MoneyFailure): boolean {
  return failure === 'notAdmin' || failure === 'notSignedIn';
}

export function failureFromUnknown(caught: unknown): MoneyFailure {
  return caught instanceof MoneyError ? caught.failure : 'failed';
}
