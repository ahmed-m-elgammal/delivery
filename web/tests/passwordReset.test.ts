import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { isResetPath, newPasswordProblem } from '../src/features/auth/domain/auth.ts';
import { createSupabaseAuthRepository } from '../src/features/auth/data/supabase-auth.ts';

test('the reset page is its own path', () => {
  assert.equal(isResetPath('/reset-password/'), true);
  assert.equal(isResetPath('/reset-password'), true);
  assert.equal(isResetPath('/reset-passwords'), false);
});

test('a new password needs 8 characters and a matching copy', () => {
  assert.equal(newPasswordProblem('short', 'short'), 'reset.errorShort');
  assert.equal(newPasswordProblem('longenough1', 'different1'), 'reset.errorMismatch');
  assert.equal(newPasswordProblem('longenough1', 'longenough1'), null);
});

const repoWith = (resetResult: unknown, updateResult: unknown = { error: null }) => {
  (globalThis as { window?: unknown }).window = { location: { origin: 'https://x.test' } };
  return createSupabaseAuthRepository({
    auth: { resetPasswordForEmail: async () => resetResult, updateUser: async () => updateResult },
  } as unknown as SupabaseClient);
};

test('an unknown address looks the same as a known one, a rate limit does not', async () => {
  await repoWith({ error: null }).requestPasswordReset('a@b.c');
  await repoWith({ error: { code: 'user_not_found' } }).requestPasswordReset('a@b.c');
  await assert.rejects(repoWith({ error: { code: 'over_email_send_rate_limit' } }).requestPasswordReset('a@b.c'));
});

test('a weak new password is a weakPassword failure', async () => {
  await assert.rejects(
    repoWith({ error: null }, { error: { code: 'weak_password' } }).setNewPassword('abc'),
    (e: { reason?: string }) => e.reason === 'weakPassword',
  );
});
