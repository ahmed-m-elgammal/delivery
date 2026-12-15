import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createSupabaseRidersRepository } from '../src/features/admin-riders/data/riders-repository.ts';
import { MoneyError, failureFromUnknown, failureOf } from '../src/features/admin-money/domain/money-error.ts';
import { riderDecisionLabelKey, riderDecisionToken } from '../src/features/admin-riders/presentation/plain-riders.ts';
import { countRiders, decisionsFor, filterRiders, parseRider, stoppedRiderFor } from '../src/features/admin-riders/domain/riders.ts';

const row = (over: Record<string, unknown>) =>
  parseRider({
    user_id: 'u', name: 'Mona', email: 'mona@x.test', phone: '010', status: 'approved',
    vendor_id: null, vendor_name: null, is_online: false, owes: 0,
    requested_at: '2026-12-15T09:00:00+00:00',
    request_generation: 'gen-0001',
    decision_revision: 'rev-0001', ...over,
  } as never);

test('parseRider reads money as whole piasters and tolerates blanks', () => {
  const rider = row({ owes: '8500', name: null, vendor_id: 'v', vendor_name: { en: 'Pizza' } });
  assert.equal(rider.owesPiasters, 8500);
  assert.equal(rider.requestedAt, '2026-12-15T09:00:00+00:00');
  assert.equal(rider.requestGeneration, 'gen-0001');
  assert.equal(rider.decisionRevision, 'rev-0001');
  assert.equal(row({ request_generation: null }).requestGeneration, '');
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
  assert.deepEqual(decisionsFor('revoked'), ['restore']);
  assert.deepEqual(decisionsFor('rejected'), ['restore']);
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
  await repo.decide('u1', 'approve', 'rev-0001');
  await repo.decide('u2', 'restore', 'rev-0002');
  await repo.link('u1', null);
  assert.deepEqual(calls, [
    ['admin_create_rider', { p_email: 'a@x.test', p_vendor: 'v1' }],
    ['admin_decide_rider', {
      p_user: 'u1', p_decision: 'approve',
      p_expected_revision: 'rev-0001',
    }],
    ['admin_decide_rider', { p_user: 'u2', p_decision: 'restore', p_expected_revision: 'rev-0002' }],
    ['admin_link_rider', { p_user: 'u1', p_vendor: null }],
  ]);
  next = { data: null, error: { message: 'admin_money:user_not_found' } };
  await assert.rejects(repo.create('nobody@x.test', null), (e) => e instanceof MoneyError && e.failure === 'userNotFound');
});

test('every decision has its own word, restore included', () => {
  assert.equal(riderDecisionLabelKey('approve'), 'admin.riders.decision.approve');
  assert.equal(riderDecisionLabelKey('reject'), 'admin.riders.decision.reject');
  assert.equal(riderDecisionLabelKey('revoke'), 'admin.riders.decision.revoke');
  assert.equal(riderDecisionLabelKey('restore'), 'admin.riders.decision.restore');
});

test('a decision sends the state it was taken on, and nothing when there is none', () => {
  assert.equal(riderDecisionToken('rev-0001'), 'rev-0001');
  assert.equal(riderDecisionToken('  rev-0002 '), 'rev-0002');
  assert.equal(riderDecisionToken(''), null);
  assert.equal(riderDecisionToken('   '), null);
  assert.equal(riderDecisionToken(undefined), null);
  assert.equal(riderDecisionToken(null), null);
});

test('a decision on a request that moved is its own failure, not a plain one', () => {
  assert.equal(failureOf({ message: 'admin_money:request_changed' }), 'requestChanged');
  assert.equal(failureFromUnknown(new MoneyError('requestChanged')), 'requestChanged');
  assert.equal(failureFromUnknown(new Error('boom')), 'failed');
});

test('Add Rider names the stopped rider whose refusal it would lift', () => {
  const riders = [
    row({ user_id: '1', email: 'stopped@x.test', status: 'revoked' }),
    row({ user_id: '2', email: 'refused@x.test', status: 'rejected' }),
    row({ user_id: '3', email: 'riding@x.test', status: 'approved' }),
    row({ user_id: '4', email: 'asking@x.test', status: 'requested' }),
  ];
  assert.equal(stoppedRiderFor(riders, 'STOPPED@x.test ')?.userId, '1');
  assert.equal(stoppedRiderFor(riders, 'refused@x.test')?.userId, '2');
  assert.equal(stoppedRiderFor(riders, 'riding@x.test'), null, 'an approved rider is not an override');
  assert.equal(stoppedRiderFor(riders, 'asking@x.test'), null, 'nor is a pending request');
  assert.equal(stoppedRiderFor(riders, 'nobody@x.test'), null);
  assert.equal(stoppedRiderFor(riders, ''), null);
});

test('Add Rider that would override a decision comes back as its own refusal', () => {
  assert.equal(failureOf({ message: 'admin_money:use_restore' }), 'useRestore');
  assert.equal(failureOf({ message: 'admin_money:no_account' }), 'noAccount');
});

test('a refused stale decision comes back from the repository as that failure', async () => {
  const client = {
    rpc: async () => ({ data: null, error: { message: 'admin_money:request_changed' } }),
  } as unknown as SupabaseClient;
  await assert.rejects(
    createSupabaseRidersRepository(client).decide('u1', 'approve', 'rev-0001'),
    (e) => e instanceof MoneyError && e.failure === 'requestChanged',
  );
});
