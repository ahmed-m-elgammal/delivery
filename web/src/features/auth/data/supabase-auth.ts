import type { SupabaseClient } from '@supabase/supabase-js';
import { SignInError, type AuthRepository, type SignInInput } from '../domain/auth.ts';

/** Supabase password sign-in takes an email or an E.164 phone number. */
export function credentialsFor(input: SignInInput) {
  const identifier = input.identifier.trim();
  return identifier.includes('@')
    ? { email: identifier, password: input.password }
    : { phone: identifier, password: input.password };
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
      const { error } = result;
      if (!error) return;
      if (error.code === 'email_not_confirmed' || error.code === 'phone_not_confirmed') {
        throw new SignInError('unconfirmed');
      }
      // Wrong details (and unknown accounts) look the same on purpose.
      if (error.code === 'invalid_credentials' || error.status === 400) {
        throw new SignInError('invalid');
      }
      throw new SignInError('unavailable');
    },
    async signOut() {
      await client.auth.signOut();
    },
  };
}
