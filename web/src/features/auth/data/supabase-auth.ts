import type { SupabaseClient } from '@supabase/supabase-js';
// The .ts extension is only here so `node --test` can load this file; the app
// build accepts it through allowImportingTsExtensions.
import { SignInError, type AuthRepository, type SignInInput } from '../domain/auth.ts';

const RESET_PATH = '/reset-password';

// Dashboard sign-in is email only until the Phone provider is switched on.
export function credentialsFor(input: SignInInput) {
  return { email: input.identifier.trim(), password: input.password };
}

function failureFor(error: { code?: string; status?: number }): SignInError {
  switch (error.code) {
    case 'email_not_confirmed':
      return new SignInError('unconfirmed');
    // Wrong details and unknown accounts look the same on purpose.
    case 'weak_password':
    case 'same_password':
      return new SignInError('weakPassword');
    case 'invalid_credentials':
      return new SignInError('invalid');
    case 'over_request_rate_limit':
    case 'over_email_send_rate_limit':
      return new SignInError('rateLimited');
    default:
      return new SignInError(error.status === 429 ? 'rateLimited' : 'unavailable');
  }
}

export function createSupabaseAuthRepository(client: SupabaseClient): AuthRepository {
  return {
    async signIn(input) {
      let result;
      try {
        result = await client.auth.signInWithPassword(credentialsFor(input));
      } catch {
        throw new SignInError('unavailable');
      }
      if (result.error) throw failureFor(result.error);
    },
    async signOut() {
      await client.auth.signOut();
    },
    async isAdmin() {
      try {
        // the row must be this login's own, whatever the policies would let through
        const { data: session } = await client.auth.getSession();
        const uid = session.session?.user.id;
        if (!uid) return false;
        const { data, error } = await client
          .from('user_roles')
          .select('role')
          .eq('user_id', uid)
          .eq('role', 'admin')
          .eq('status', 'approved')
          .limit(1);
        return !error && (data?.length ?? 0) > 0;
      } catch {
        return false;
      }
    },
    async requestPasswordReset(email) {
      let result;
      try {
        result = await client.auth.resetPasswordForEmail(email.trim(), {
          redirectTo: `${window.location.origin}${RESET_PATH}/`,
        });
      } catch {
        throw new SignInError('unavailable');
      }
      // an unknown address is not an error here: the screen must not reveal accounts
      if (result.error && result.error.code !== 'user_not_found') throw failureFor(result.error);
    },
    async setNewPassword(password) {
      let result;
      try {
        result = await client.auth.updateUser({ password });
      } catch {
        throw new SignInError('unavailable');
      }
      if (result.error) throw failureFor(result.error);
    },
    async hasSession() {
      try {
        const { data, error } = await client.auth.getSession();
        return !error && data.session !== null;
      } catch {
        return false;
      }
    },
  };
}
