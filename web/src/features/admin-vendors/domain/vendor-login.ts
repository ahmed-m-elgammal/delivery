// The login a shop gets when an admin adds it: the address it is built from,
// the password the admin reads out, and the function's answers worded for the
// screen. Pure functions, so every rule is tested without a browser.
//
// The address rule is the function's rule (supabase/functions/create-vendor-login/
// rules.ts) written out again here on purpose: the form has to show the address
// before anything is created, and the server has the last word. The panel after
// the action shows the address the server actually made, number and all.

export const INTERNAL_DOMAIN = 'marketak.internal';

/** The longest local part an address may have (RFC 5321). */
const MAX_LOCAL = 64;

/**
 * The address's local part from the shop's English name: lowercase, spaces and
 * punctuation to underscores, runs of them collapsed, ends trimmed. Accents are
 * folded first, so "Café" is `cafe` and not `caf`.
 *
 * A name that leaves nothing behind - one written in Arabic, or all
 * punctuation - falls back to the shop's slug. Both empty means `vendor`.
 */
export function loginLocalPart(nameEn: string, slug: string): string {
  const folded = nameEn.normalize('NFD').replace(/[\u0300-\u036f]/g, '');
  let local = folded.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '');
  if (local.length < 2) local = slug.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '');
  if (local.length < 2) local = 'vendor';
  return local.slice(0, MAX_LOCAL);
}

/** The address the form shows before the admin confirms. */
export function loginAddress(nameEn: string, slug: string): string {
  return `${loginLocalPart(nameEn, slug)}@${INTERNAL_DOMAIN}`;
}

/** The password the form shows: 16 characters, letters and digits. */
export const PASSWORD_LENGTH = 16;

/**
 * No 0/O/1/l/I: this password is read out loud or typed off a screen by someone
 * who did not choose it.
 */
const PASSWORD_ALPHABET = 'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';

function randomBytes(length: number): Uint8Array {
  const bytes = new Uint8Array(length);
  crypto.getRandomValues(bytes);
  return bytes;
}

/**
 * A password, from the platform's own randomness. Four bytes become one
 * character by scaling, so no character of the alphabet is likelier than
 * another and the result never depends on how the bytes fell.
 */
export function generatePassword(bytes: (length: number) => Uint8Array = randomBytes): string {
  const raw = bytes(PASSWORD_LENGTH * 4);
  const out: string[] = [];
  for (let index = 0; index < PASSWORD_LENGTH; index += 1) {
    const at = index * 4;
    const value = ((raw[at] << 24) | (raw[at + 1] << 16) | (raw[at + 2] << 8) | raw[at + 3]) >>> 0;
    out.push(PASSWORD_ALPHABET[Math.floor((value / 4294967296) * PASSWORD_ALPHABET.length)]);
  }
  return out.join('');
}

/** The function checks the same shape: what an admin reads out has to fit it. */
export function passwordProblem(value: string): boolean {
  return value.length < 12 || value.length > 72;
}

/** A login that now runs the shop, and whether this action made it. */
export interface VendorLogin {
  email: string;
  /** False when an address the admin named was linked instead of a new login. */
  created: boolean;
}

export type VendorLoginFailure =
  | 'notAllowed'
  | 'sessionExpired'
  | 'badEmail'
  | 'badPassword'
  | 'ownerExists'
  | 'noLogin'
  | 'noVendor'
  | 'noAddress'
  | 'createFailed'
  | 'linkFailed'
  /** The login was made and not linked, and could not be removed again. */
  | 'loginKept'
  | 'notDeployed'
  | 'failed';

export class VendorLoginError extends Error {
  readonly code: VendorLoginFailure;
  /** The address the function named, when its answer carries one. */
  readonly email: string | null;

  constructor(code: VendorLoginFailure, email: string | null = null) {
    super(`vendorLogin:${code}`);
    this.code = code;
    this.email = email;
  }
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
export function vendorLoginFailureFrom(status: number, error: string): VendorLoginFailure {
  if (status === 401) return 'sessionExpired';
  if (status === 403) return 'notAllowed';
  if (status === 400) {
    if (error === 'bad_email') return 'badEmail';
    if (error === 'bad_password') return 'badPassword';
    return 'failed';
  }
  if (status === 404) return error === 'vendor_not_found' ? 'noVendor' : 'notDeployed';
  if (error === 'owner_exists') return 'ownerExists';
  if (error === 'no_login') return 'noLogin';
  if (error === 'no_vendor') return 'noVendor';
  if (error === 'no_address') return 'noAddress';
  if (error === 'create_failed') return 'createFailed';
  if (error === 'link_failed') return 'linkFailed';
  if (error === 'link_failed_login_kept') return 'loginKept';
  return 'failed';
}

interface LoginWire {
  status?: unknown;
  email?: unknown;
}

/** The function's answer, as the screen reads it. */
export function parseVendorLogin(wire: unknown, fallbackEmail: string): VendorLogin {
  const body = (wire ?? {}) as LoginWire;
  const email = typeof body.email === 'string' && body.email.trim() !== ''
    ? body.email
    : fallbackEmail;
  return { email, created: body.status === 'created' };
}
