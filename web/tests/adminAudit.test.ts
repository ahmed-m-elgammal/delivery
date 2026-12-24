import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  DIFF_NULL_FALLBACK,
  actorSearchTerm,
  auditFailureFor,
  dayEnd,
  dayStart,
  describeDiff,
  diffKeyLabel,
  hasFilters,
  localDay,
  orderCodeTerm,
  actorTextTerm,
  parseAuditRow,
  reasonLabel,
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
  assert.deepEqual(
    pairs.map((pair) => [pair.key, pair.value]),
    [
      ['rider_id', 'r-7'],
      ['parts', '2'],
      ['open', 'false'],
      // a null keeps its key and says so in words; dropping it left the unlink
      // row reading "no details recorded", which is the opposite of what it did
      ['gone', ''],
      ['tags', 'a, b'],
    ],
  );
  assert.equal(pairs[3]?.valueLabelKey, DIFF_NULL_FALLBACK);
  const long = describeDiff({ note: 'x'.repeat(200) })[0];
  assert.ok(long && long.value.length < 200);
  assert.deepEqual(describeDiff(null), []);
});

test('known diff keys and reason codes carry a label; anything else stays raw', () => {
  assert.equal(diffKeyLabel('part_id'), 'admin.audit.key.part_id');
  assert.equal(diffKeyLabel('rider_id'), 'admin.audit.key.rider_id');
  assert.equal(diffKeyLabel('something_new'), null);
  assert.equal(reasonLabel('customer_refused'), 'admin.audit.reason.customer_refused');
  assert.equal(reasonLabel('vendor closed by phone'), null);

  const [reason, rider, other] = describeDiff({
    reason: 'customer_refused',
    rider_id: 'r-7',
    made_up_key: 'a reason someone typed',
  });
  assert.equal(reason?.keyLabelKey, 'admin.audit.key.reason');
  assert.equal(reason?.valueLabelKey, 'admin.audit.reason.customer_refused');
  assert.equal(rider?.keyLabelKey, 'admin.audit.key.rider_id');
  assert.equal(rider?.valueLabelKey, null);
  assert.equal(other?.keyLabelKey, null);
  assert.equal(other?.valueLabelKey, null);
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

  // Every demo row is dated inside today's local day, so the day filter keeps
  // all of them at any hour, including just past local midnight.
  assert.ok(all.rows.every((row) => localDay(row.at) === today));

  const todayOnly = await adminAuditRepository.list({ actorId: null, action: '', from: today, to: today, offset: 0, limit: 50 });
  assert.equal(todayOnly.total, all.total);

  const past = await adminAuditRepository.list({ actorId: null, action: '', from: '2020-01-01', to: '2020-01-02', offset: 0, limit: 50 });
  assert.equal(past.total, 0);
  assert.equal(past.rows.length, 0);
});

test('the Who box narrows the trail by what is typed, not only by a picked admin', async () => {
  const all = await adminAuditRepository.list({ actorId: null, action: '', from: '', to: '', offset: 0, limit: 50 });

  // a name typed into Who answers for that name: the count and the rows move
  // together, which is the fault the trail shipped with ("7 of 7" over a
  // filtered list)
  const typed = await adminAuditRepository.list({ actorId: null, actorText: 'mona', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.ok(typed.total > 0);
  assert.ok(typed.total < all.total);
  assert.ok(typed.rows.every((row) => row.actorName === 'Mona'));

  // nobody matches: an empty page with a count of nothing, never the whole trail
  const nobody = await adminAuditRepository.list({ actorId: null, actorText: 'zzzz', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.equal(nobody.total, 0);
  assert.equal(nobody.rows.length, 0);

  // one letter is not a search yet, so the trail does not empty on the way to a word
  const oneLetter = await adminAuditRepository.list({ actorId: null, actorText: 'z', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.equal(oneLetter.total, all.total);

  // a picked admin still wins over the text that found them
  const picked = await adminAuditRepository.list({ actorId: 'a3', actorText: 'mona', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.ok(picked.rows.every((row) => row.actorId === 'a3'));
});

test('the order number finds the row about that order, a cancel included', async () => {
  const cancelled = await adminAuditRepository.list({ actorId: null, orderCode: 'MK-1065', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.equal(cancelled.total, 1);
  assert.equal(cancelled.rows[0].action, 'admin_cancel_order');
  assert.equal(cancelled.rows[0].orderCode, 'MK-1065');

  // a part of a code is enough, and case does not matter
  const partial = await adminAuditRepository.list({ actorId: null, orderCode: 'mk-105', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.ok(partial.total > 0);
  assert.ok(partial.rows.every((row) => (row.orderCode ?? '').toLowerCase().includes('mk-105')));

  const unknown = await adminAuditRepository.list({ actorId: null, orderCode: 'MK-9999', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.equal(unknown.total, 0);
});

test('a text filter counts as a filter only once it would narrow the list', () => {
  assert.equal(hasFilters({ actorId: null, actorText: 'zz', action: '', from: '', to: '' }), true);
  assert.equal(hasFilters({ actorId: null, orderCode: 'MK', action: '', from: '', to: '' }), true);
  assert.equal(hasFilters({ actorId: null, actorText: 'z', orderCode: 'M', action: '', from: '', to: '' }), false);
  // the punctuation PostgREST reads as syntax is dropped, and a code stays one token
  assert.equal(orderCodeTerm('  (MK-1065) '), 'MK-1065');
  assert.equal(actorTextTerm('  Mona  '), 'Mona');
});
