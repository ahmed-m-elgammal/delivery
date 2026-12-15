// Sign-in contract the screens and hooks depend on. Vendor dashboard sign-in
// is email + password (Ali 52950802); the customer/rider app stays Apple or
// Google only.
export interface SignInInput {
  identifier: string;
  password: string;
}

export type SignInFailure = 'invalid' | 'unconfirmed' | 'rateLimited' | 'unavailable' | 'weakPassword';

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
  /** The signed-in user holds an approved admin role (read on their own session). */
  isAdmin(): Promise<boolean>;
  /** Email a reset link. Never says whether the address has an account. */
  requestPasswordReset(email: string): Promise<void>;
  /** Set a new password for the session the reset link opened. */
  setNewPassword(password: string): Promise<void>;
}

export type GateDecision = 'allow' | 'toLogin' | 'toHome';

const LOGIN_PATH = '/login';
/** The admin sign-in: same form, its own wording (see login-copy.ts). */
const ADMIN_LOGIN_PATH = '/admin/login';
const RESET_PATH = '/reset-password';

/** The page the reset email links to. It works from the session that link opens. */
export function isResetPath(pathname: string): boolean {
  return pathname.replace(/\/+$/, '') === RESET_PATH;
}

/**
 * Which way a route goes for a visitor. This is the screen-level gate only:
 * what a signed-out visitor can read from the database is decided by the
 * database rules, not by this check.
 */
export function isLoginPath(pathname: string): boolean {
  const clean = pathname.replace(/\/+$/, '');
  return clean === LOGIN_PATH || clean === ADMIN_LOGIN_PATH;
}

export function gateDecision(pathname: string, signedIn: boolean): GateDecision {
  if (isLoginPath(pathname)) return signedIn ? 'toHome' : 'allow';
  return signedIn ? 'allow' : 'toLogin';
}

const ADMIN_PREFIX = '/admin';

export function isAdminPath(pathname: string): boolean {
  const clean = pathname.replace(/\/+$/, '');
  return clean === ADMIN_PREFIX || clean.startsWith(`${ADMIN_PREFIX}/`);
}

/**
 * Admin screens are for admins: anyone else goes to the vendor home. A screen
 * redirect only, like gateDecision; the database rules and the admin-only
 * functions stay the real boundary.
 */
export function adminGateDecision(pathname: string, isAdmin: boolean): 'allow' | 'toHome' {
  return isAdminPath(pathname) && !isAdmin ? 'toHome' : 'allow';
}

export const MIN_NEW_PASSWORD_LENGTH = 8;

/** Which message a new password earns, or null when it is fine. Pure, so it is tested. */
export function newPasswordProblem(password: string, confirm: string): string | null {
  if (password.length < MIN_NEW_PASSWORD_LENGTH) return 'reset.errorShort';
  if (password !== confirm) return 'reset.errorMismatch';
  return null;
}
