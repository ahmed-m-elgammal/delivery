import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createSupabaseRidersRepository } from '../src/features/admin-riders/data/riders-repository.ts';
import { MoneyError, failureFromUnknown, failureOf } from '../src/features/admin-money/domain/money-error.ts';
import { riderDecisionLabelKey, riderDecisionVersion } from '../src/features/admin-riders/presentation/plain-riders.ts';
import { countRiders, decisionsFor, filterRiders, parseRider } from '../src/features/admin-riders/domain/riders.ts';

const row = (over: Record<string, unknown>) =>
  parseRider({
    user_id: 'u', name: 'Mona', email: 'mona@x.test', phone: '010', status: 'approved',
    vendor_id: null, vendor_name: null, is_online: false, owes: 0,
    requested_at: '2026-12-15T09:00:00+00:00', ...over,
  } as never);

test('parseRider reads money as whole piasters and tolerates blanks', () => {
  const rider = row({ owes: '8500', name: null, vendor_id: 'v', vendor_name: { en: 'Pizza' } });
  assert.equal(rider.owesPiasters, 8500);
  assert.equal(rider.requestedAt, '2026-12-15T09:00:00+00:00');
  assert.equal(rider.name, '');
  assert.equal(rider.vendorNameAr, 'Pizza');
  assert.equal(row({ owes: 'junk' }).owesPiasters, 0);
  assert.equal(row({ status: 'weird' }).status, 'requested');
});

test('filter and counts by status and search', () => {
  const riders = [row({ user_id: '1', status: 'requested', name: 'Ali' }), row({ user_id: '2', name: 'Sara' }), row({ user_id: '3', status: 'revoked', email: 'sara2@x.test' })];
  assert.deepEqual(countRiders(riders), { all: 3, requested: 1, approved: 1, rejected: 0, revoked: 1 });
  assert.equal(filterRiders(riders, 'requested', '').length, 1);
  assert.deepEqual(filterRiders(riders, 'all', ' SARA ').map((r) => r.userId), ['2', '3']);
});

test('the decisions offered follow the status', () => {
  assert.deepEqual(decisionsFor('requested'), ['approve', 'reject']);
  assert.deepEqual(decisionsFor('approved'), ['revoke']);
  assert.deepEqual(decisionsFor('revoked'), ['approve']);
  assert.deepEqual(decisionsFor('rejected'), ['approve']);
});

test('the repository calls the admin functions and types their failures', async () => {
  const calls: [string, unknown][] = [];
  let next: { data: unknown; error: { message: string } | null } = { data: [], error: null };
  const client = {
    rpc: async (name: string, args: unknown) => {
      calls.push([name, args]);
      return next;
    },
  } as unknown as SupabaseClient;
  const repo = createSupabaseRidersRepository(client);
  await repo.create('a@x.test', 'v1');
  await repo.decide('u1', 'approve', '2026-12-15T09:00:00+00:00');
  await repo.decide('u2', 'approve', null);
  await repo.link('u1', null);
  assert.deepEqual(calls, [
    ['admin_create_rider', { p_email: 'a@x.test', p_vendor: 'v1' }],
    ['admin_decide_rider', {
      p_user: 'u1', p_decision: 'approve',
      p_expected_requested_at: '2026-12-15T09:00:00+00:00',
    }],
    ['admin_decide_rider', { p_user: 'u2', p_decision: 'approve', p_expected_requested_at: null }],
    ['admin_link_rider', { p_user: 'u1', p_vendor: null }],
  ]);
  next = { data: null, error: { message: 'admin_money:user_not_found' } };
  await assert.rejects(repo.create('nobody@x.test', null), (e) => e instanceof MoneyError && e.failure === 'userNotFound');
});

test('a decision button says what it does for the row it sits on', () => {
  assert.equal(riderDecisionLabelKey('requested', 'approve'), 'admin.riders.decision.approve');
  assert.equal(riderDecisionLabelKey('requested', 'reject'), 'admin.riders.decision.reject');
  assert.equal(riderDecisionLabelKey('approved', 'revoke'), 'admin.riders.decision.revoke');
  assert.equal(riderDecisionLabelKey('rejected', 'approve'), 'admin.riders.decision.restore');
  assert.equal(riderDecisionLabelKey('revoked', 'approve'), 'admin.riders.decision.restore');
});

test('only a waiting request sends the version its decision was taken on', () => {
  assert.equal(riderDecisionVersion('requested', '2026-12-15T09:00:00+00:00'), '2026-12-15T09:00:00+00:00');
  assert.equal(riderDecisionVersion('requested', ''), null);
  assert.equal(riderDecisionVersion('requested', undefined), null);
  assert.equal(riderDecisionVersion('approved', '2026-12-15T09:00:00+00:00'), null);
  assert.equal(riderDecisionVersion('revoked', '2026-12-15T09:00:00+00:00'), null);
});

test('a decision on a request that moved is its own failure, not a plain one', () => {
  assert.equal(failureOf({ message: 'admin_money:request_changed' }), 'requestChanged');
  assert.equal(failureFromUnknown(new MoneyError('requestChanged')), 'requestChanged');
  assert.equal(failureFromUnknown(new Error('boom')), 'failed');
});

test('a refused stale decision comes back from the repository as that failure', async () => {
  const client = {
    rpc: async () => ({ data: null, error: { message: 'admin_money:request_changed' } }),
  } as unknown as SupabaseClient;
  await assert.rejects(
    createSupabaseRidersRepository(client).decide('u1', 'approve', '2026-12-15T09:00:00+00:00'),
    (e) => e instanceof MoneyError && e.failure === 'requestChanged',
  );
});
