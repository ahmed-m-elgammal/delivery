// Sign-in contract the screens and hooks depend on. Vendor dashboard sign-in
// is email + password (Ali 52950802); the customer/rider app stays Apple or
// Google only.
export interface SignInInput {
  identifier: string;
  password: string;
}

export type SignInFailure = 'invalid' | 'unconfirmed' | 'rateLimited' | 'unavailable';

/** Thrown by signIn; the hook maps `reason` to a translated message. */
export class SignInError extends Error {
  readonly reason: SignInFailure;
  constructor(reason: SignInFailure) {
    super(reason);
    this.reason = reason;
  }
}

export interface AuthRepository {
  signIn(input: SignInInput): Promise<void>;
  signOut(): Promise<void>;
  /** A stored, usable session exists (read from the client's own storage). */
  hasSession(): Promise<boolean>;
}

export type GateDecision = 'allow' | 'toLogin' | 'toHome';

const LOGIN_PATH = '/login';

/**
 * Which way a route goes for a visitor. This is the screen-level gate only:
 * what a signed-out visitor can read from the database is decided by the
 * database rules, not by this check.
 */
export function isLoginPath(pathname: string): boolean {
  return pathname.replace(/\/+$/, '') === LOGIN_PATH;
}

export function gateDecision(pathname: string, signedIn: boolean): GateDecision {
  if (isLoginPath(pathname)) return signedIn ? 'toHome' : 'allow';
  return signedIn ? 'allow' : 'toLogin';
}
