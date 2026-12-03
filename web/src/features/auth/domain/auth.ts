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
}
