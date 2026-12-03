// Sign-in seam. The dashboard will call Supabase Auth here (signInWithPassword,
// or an OAuth redirect); the screens and hooks only know this interface.
//
// OPEN DECISION for Ali: the app's rule is Google or Apple sign-in only. That
// rule was written for the customer/rider app. The vendor dashboard runs on a
// shared restaurant tablet, so this fixture build shows email + password and
// the decision is flagged in the PR instead of being assumed.
export interface SignInInput {
  identifier: string;
  password: string;
}

export interface AuthRepository {
  signIn(input: SignInInput): Promise<void>;
}

const MOCK_LATENCY_MS = 650;

export const authRepository: AuthRepository = {
  async signIn(_input: SignInInput): Promise<void> {
    await new Promise((resolve) => window.setTimeout(resolve, MOCK_LATENCY_MS));
  },
};
