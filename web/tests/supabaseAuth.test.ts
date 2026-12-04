import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { SignInError, gateDecision } from '../src/features/auth/domain/auth.ts';
import {
  createSupabaseAuthRepository,
  credentialsFor,
} from '../src/features/auth/data/supabase-auth.ts';

type Reply = { error: { code?: string; status?: number } | null } | 'throw';

function repoWith(reply: Reply, calls: unknown[] = [], session: unknown = { data: { session: null }, error: null }) {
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
      async getSession() {
        return session;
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

test('hasSession is true only for a stored session and never throws', async () => {
  const has = (session: unknown) => repoWith({ error: null }, [], session).hasSession();
  assert.equal(await has({ data: { session: { access_token: 'x' } }, error: null }), true);
  assert.equal(await has({ data: { session: null }, error: null }), false);
  assert.equal(await has({ data: { session: null }, error: { message: 'boom' } }), false);
  assert.equal(await has(Promise.reject(new Error('storage'))).catch(() => 'threw'), false);
});

test('gate: signed out goes to login, signed in skips it, login stays reachable', () => {
  assert.equal(gateDecision('/', false), 'toLogin');
  assert.equal(gateDecision('/menu/import/', false), 'toLogin');
  assert.equal(gateDecision('/login/', false), 'allow');
  assert.equal(gateDecision('/login', false), 'allow');
  assert.equal(gateDecision('/login/', true), 'toHome');
  assert.equal(gateDecision('/menu/', true), 'allow');
});

test('admin screens are for admins, everyone else goes home', async () => {
  const { adminGateDecision, isAdminPath } = await import('../src/features/auth/domain/auth.ts');
  assert.equal(isAdminPath('/admin/'), true);
  assert.equal(isAdminPath('/admin/approvals'), true);
  assert.equal(isAdminPath('/administrator/'), false);
  assert.equal(adminGateDecision('/admin/approvals/', false), 'toHome');
  assert.equal(adminGateDecision('/admin/', true), 'allow');
  assert.equal(adminGateDecision('/menu/', false), 'allow');
});

test('isAdmin reads an approved admin role on the own session and fails closed', async () => {
  const filters: string[] = [];
  const mk = (result: unknown, uid: string | null = 'u1') =>
    createSupabaseAuthRepository({
      auth: { getSession: async () => ({ data: { session: uid ? { user: { id: uid } } : null } }) },
      from: () => {
        const chain = {
          select: () => chain,
          eq: (column: string) => {
            filters.push(column);
            return chain;
          },
          limit: async () => result,
        };
        return chain;
      },
    } as unknown as SupabaseClient);
  assert.equal(await mk({ data: [{ role: 'admin' }], error: null }).isAdmin(), true);
  assert.equal(await mk({ data: [], error: null }).isAdmin(), false);
  assert.equal(await mk({ data: null, error: { code: '42501' } }).isAdmin(), false);
  assert.equal(filters.includes('user_id'), true, 'the role row is filtered to the own user');
  assert.equal(await mk({ data: [{ role: 'admin' }], error: null }, null).isAdmin(), false, 'no session, no admin');
});
