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

test('credentials are the trimmed email and the password, nothing else', () => {
  assert.deepEqual(credentialsFor(input), { email: 'a@b.com', password: 'secret1' });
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
  assert.equal(await reasonOf({ error: { code: 'over_request_rate_limit', status: 429 } }), 'rateLimited');
  assert.equal(await reasonOf({ error: { status: 429 } }), 'rateLimited');
  // Broad 400s (provider disabled, validation, weak password) are not "wrong details".
  assert.equal(await reasonOf({ error: { code: 'validation_failed', status: 400 } }), 'unavailable');
  assert.equal(await reasonOf({ error: { code: 'unexpected_failure', status: 500 } }), 'unavailable');
  assert.equal(await reasonOf('throw'), 'unavailable');
});

test('sign out calls the client', async () => {
  const calls: unknown[] = [];
  await repoWith({ error: null }, calls).signOut();
  assert.deepEqual(calls, ['signOut']);
});
