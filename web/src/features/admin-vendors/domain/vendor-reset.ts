// The password an admin sets on a shop's owner login, from the shop's Manage
// sheet: what the reset-vendor-password function answers, worded for the screen.
// Pure functions, so every refusal is tested without a browser.
//
// Why a shop needs this at all: the console makes a shop's login when it makes
// the shop, and the four original shops run on addresses on marketak.internal -
// a domain nobody can receive mail on. The usual "forgot your password" mail
// cannot reach them, so a password lost is a shop locked out for good, and this
// is the only way back in.

export type VendorResetFailure =
  | 'notAllowed'
  | 'sessionExpired'
  /** The shop has no owner login yet: the sheet says to make one, not "failed". */
  | 'noOwnerLogin'
  /** The owner row points at a login the auth server no longer has. */
  | 'loginGone'
  | 'noVendor'
  | 'badPassword'
  /** The login could not be read before the button: nothing was attempted. */
  | 'readFailed'
  /** The password is the new one and the audit row is not: its own sentence. */
  | 'auditFailed'
  | 'notDeployed'
  | 'failed';

export class VendorResetError extends Error {
  readonly code: VendorResetFailure;

  constructor(code: VendorResetFailure) {
    super(`vendorReset:${code}`);
    this.code = code;
  }
}

/**
 * What the function answered: the owner's address, when it has one on file, and
 * which of the two answers it was - a read (`owner`) or a change (`reset`). The
 * screen keeps them apart so a read can never pass for a reset.
 */
export interface VendorReset {
  status: 'reset' | 'owner' | 'unknown';
  email: string | null;
}

/**
 * The function's own answers, worded. A 401 is its own failure and not "you are
 * not an admin": the session ended, and telling a signed-out admin to ask for
 * permission sends them to the wrong place.
 *
 * A 404 is two different things: the shop is gone (`vendor_not_found`), or the
 * function is not deployed on this project at all and the gateway answered
 * instead. The second one is said out loud rather than shown as a plain failure.
 */
export function vendorResetFailureFrom(status: number, error: string): VendorResetFailure {
  if (status === 401) return 'sessionExpired';
  if (status === 403) return 'notAllowed';
  if (status === 400) return error === 'bad_password' ? 'badPassword' : 'failed';
  if (status === 404) return error === 'vendor_not_found' ? 'noVendor' : 'notDeployed';
  if (status === 409) {
    if (error === 'login_gone') return 'loginGone';
    if (error === 'no_owner_login') return 'noOwnerLogin';
    return 'failed';
  }
  // `reset_failed` is the plain failure: the password was not changed, which is
  // the same sentence whether the auth server refused the password or the call
  // never arrived. Only the audit failure says something different.
  if (error === 'audit_failed') return 'auditFailed';
  return 'failed';
}

/** The sentence a failure reads as, so a test can assert the key and both dictionaries. */
export function resetFailureKey(failure: VendorResetFailure): string {
  return `admin.vendors.reset.failure.${failure}`;
}

/** The function's answer, as the screen reads it. */
export function parseVendorReset(wire: unknown): VendorReset {
  const body = (wire ?? {}) as { status?: unknown; email?: unknown };
  const status = body.status === 'reset' || body.status === 'owner' ? body.status : 'unknown';
  return {
    status,
    email: typeof body.email === 'string' && body.email.trim() !== '' ? body.email : null,
  };
}
