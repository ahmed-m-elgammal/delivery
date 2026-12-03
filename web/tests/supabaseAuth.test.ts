import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { SignInError } from '../src/features/auth/domain/auth.ts';
import {
  createSupabaseAuthRepository,
  credentialsFor,
} from '../src/features/auth/data/supabase-auth.ts';

type Reply = { error: { code?: string; status?: number } | null } | 'throw';

function repoWith(reply: Reply, calls: unknown[] = []) {
  const client = {
    auth: {
      async signInWithPassword(args: unknown) {
        calls.push(args);
        if (reply === 'throw') throw new Error('offline');
        return reply;
      },
      async signOut() {
        calls.push('signOut');
      },
    },
  } as unknown as SupabaseClient;
  return createSupabaseAuthRepository(client);
}

const input = { identifier: ' a@b.com ', password: 'secret1' };

test('an at-sign means email, anything else is sent as a phone number', () => {
  assert.deepEqual(credentialsFor(input), { email: 'a@b.com', password: 'secret1' });
  assert.deepEqual(credentialsFor({ identifier: '+201001234567', password: 'x' }), {
    phone: '+201001234567',
    password: 'x',
  });
});

test('success resolves and sends the trimmed email', async () => {
  const calls: unknown[] = [];
  await repoWith({ error: null }, calls).signIn(input);
  assert.deepEqual(calls, [{ email: 'a@b.com', password: 'secret1' }]);
});

test('failures map to a reason the screen can translate', async () => {
  const reasonOf = async (reply: Reply) => {
    try {
      await repoWith(reply).signIn(input);
    } catch (error) {
      return error instanceof SignInError ? error.reason : 'other';
    }
    return 'none';
  };
  assert.equal(await reasonOf({ error: { code: 'invalid_credentials', status: 400 } }), 'invalid');
  assert.equal(await reasonOf({ error: { code: 'email_not_confirmed', status: 400 } }), 'unconfirmed');
  assert.equal(await reasonOf({ error: { code: 'unexpected_failure', status: 500 } }), 'unavailable');
  assert.equal(await reasonOf('throw'), 'unavailable');
});

test('sign out calls the client', async () => {
  const calls: unknown[] = [];
  await repoWith({ error: null }, calls).signOut();
  assert.deepEqual(calls, ['signOut']);
});
