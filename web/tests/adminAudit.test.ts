import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  actorSearchTerm,
  auditFailureFor,
  dayEnd,
  dayStart,
  describeDiff,
  hasFilters,
  localDay,
  parseAuditRow,
} from '../src/features/admin-audit/domain/audit.ts';
import { adminAuditRepository } from '../src/features/admin-audit/data/mock-audit-repository.ts';

const ROW = {
  id: 42,
  actor_id: 'a1',
  action: 'admin_cancel_order',
  table_name: 'orders',
  row_id: 'o-1',
  diff: { parts: 2 },
  at: '2026-12-04T10:15:00.000Z',
};

test('an audit row keeps its shape and takes the actor name from the lookup', () => {
  const named = parseAuditRow(ROW, { a1: 'Ali' });
  assert.equal(named.id, '42');
  assert.equal(named.actorName, 'Ali');
  assert.equal(named.tableName, 'orders');
  assert.deepEqual(named.diff, { parts: 2 });

  const unnamed = parseAuditRow({ ...ROW, actor_id: null, diff: null });
  assert.equal(unnamed.actorId, null);
  assert.equal(unnamed.actorName, null);
  assert.equal(unnamed.diff, null);
});

test('a day filter starts at local midnight and ends at local end of day', () => {
  const from = dayStart('2026-12-01');
  const to = dayEnd('2026-12-01');
  assert.ok(from && to);
  assert.equal(new Date(from).getHours(), 0);
  assert.equal(new Date(from).getMinutes(), 0);
  assert.equal(new Date(to).getTime() - new Date(from).getTime(), 86_400_000 - 1);
  assert.equal(localDay(from), '2026-12-01');
  assert.equal(dayStart(''), null);
  assert.equal(dayEnd('12/01/2026'), null);
});

test('a permission failure is worded by the screen, never as server text', () => {
  assert.equal(auditFailureFor({ code: '42501', message: 'permission denied for table audit_log' }), 'notAllowed');
  assert.equal(auditFailureFor({ code: 'PGRST301', message: 'JWT expired' }), 'failed');
  assert.equal(auditFailureFor(null), 'failed');
});

test('the diff reads as pairs, and long values are cut', () => {
  const pairs = describeDiff({ rider_id: 'r-7', parts: 2, open: false, gone: null, tags: ['a', 'b'] });
  assert.deepEqual(pairs, [
    { key: 'rider_id', value: 'r-7' },
    { key: 'parts', value: '2' },
    { key: 'open', value: 'false' },
    { key: 'tags', value: 'a, b' },
  ]);
  const long = describeDiff({ note: 'x'.repeat(200) })[0];
  assert.ok(long && long.value.length < 200);
  assert.deepEqual(describeDiff(null), []);
});

test('filters are on only when they would narrow the list', () => {
  assert.equal(hasFilters({ actorId: null, action: '', from: '', to: '' }), false);
  assert.equal(hasFilters({ actorId: 'a1', action: '', from: '', to: '' }), true);
  assert.equal(hasFilters({ actorId: null, action: 'admin_cancel_order', from: '', to: '' }), true);
  assert.equal(hasFilters({ actorId: null, action: '', from: '2026-12-01', to: '' }), true);
});

test('actor search text cannot carry PostgREST syntax', () => {
  assert.equal(actorSearchTerm('  Ali  '), 'Ali');
  assert.equal(actorSearchTerm('a,b(c)%'), 'a b c');
});

test('the trail filters by actor, action and day, and pages the rest', async () => {
  const today = localDay(new Date().toISOString());
  const all = await adminAuditRepository.list({ actorId: null, action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.ok(all.total > 0);
  assert.equal(all.rows.length, all.total);
  assert.equal(all.hasMore, false);

  const firstPage = await adminAuditRepository.list({ actorId: null, action: '', from: '', to: '', offset: 0, limit: 3 });
  assert.equal(firstPage.rows.length, 3);
  assert.equal(firstPage.hasMore, true);
  assert.equal(firstPage.total, all.total);

  const refused = await adminAuditRepository.list({ actorId: null, action: 'admin_record_refusal', from: '', to: '', offset: 0, limit: 50 });
  assert.ok(refused.rows.every((row) => row.action === 'admin_record_refusal'));

  const oneActor = await adminAuditRepository.list({ actorId: 'a2', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.ok(oneActor.rows.every((row) => row.actorId === 'a2'));

  const todayOnly = await adminAuditRepository.list({ actorId: null, action: '', from: today, to: today, offset: 0, limit: 50 });
  assert.equal(todayOnly.total, all.total);

  const past = await adminAuditRepository.list({ actorId: null, action: '', from: '2020-01-01', to: '2020-01-02', offset: 0, limit: 50 });
  assert.equal(past.total, 0);
  assert.equal(past.rows.length, 0);
});
