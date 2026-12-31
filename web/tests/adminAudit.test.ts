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
  orderCodeTerms,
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

test('the order number finds the row about that order, in every form the box can be typed', async () => {
  // 0134 stores the code as MK- plus the order number padded to six digits, and
  // the demo trail now stores it the same way. The box is typed short - the hint
  // said MK-1065 - so the short form, the padded form and the bare digits all
  // have to find the row. Before this, the short form answered nothing, with no
  // error, and an admin asking who cancelled MK-1065 was told nothing happened.
  // every separator an operator can type or paste instead of the hyphen, and an
  // Arabic keyboard's digits: the console is Arabic-first, so a code typed there
  // arrives in Arabic-Indic digits unless the keyboard is switched
  for (const typed of ['MK-1065', 'MK-001065', '1065', 'MK 1065', 'MK\u00a01065', 'MK\u20131065', 'MK_1065', 'MK.1065', 'MK1065', 'MK-\u0661\u0660\u0666\u0665']) {
    const found = await adminAuditRepository.list({ actorId: null, orderCode: typed, action: '', from: '', to: '', offset: 0, limit: 50 });
    assert.equal(found.total, 1, `${typed} must find the order the trail stores as MK-001065`);
    assert.equal(found.rows[0].action, 'admin_cancel_order');
    assert.equal(found.rows[0].orderCode, 'MK-001065');
  }

  // a part of a code is still enough, and case does not matter
  const partial = await adminAuditRepository.list({ actorId: null, orderCode: 'mk-105', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.deepEqual(partial.rows.map((row) => row.orderCode).sort(), ['MK-001051', 'MK-001058']);

  const unknown = await adminAuditRepository.list({ actorId: null, orderCode: 'MK-9999', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.equal(unknown.total, 0);
});

test('a text filter counts as a filter only once it would narrow the list', () => {
  assert.equal(hasFilters({ actorId: null, actorText: 'zz', action: '', from: '', to: '' }), true);
  assert.equal(hasFilters({ actorId: null, orderCode: 'MK', action: '', from: '', to: '' }), true);
  assert.equal(hasFilters({ actorId: null, actorText: 'z', orderCode: 'M', action: '', from: '', to: '' }), false);
  // the punctuation PostgREST reads as syntax is dropped, and a code stays one token
  assert.equal(orderCodeTerm('  (MK-1065) '), 'MK-1065');
  // the code the database stores, from each form the box is typed in
  assert.deepEqual(orderCodeTerms('MK-1065'), ['MK-001065', '1065']);
  assert.deepEqual(orderCodeTerms('mk-001065'), ['MK-001065']);
  assert.deepEqual(orderCodeTerms('1065'), ['1065']);
  assert.deepEqual(orderCodeTerms('M'), []);
  // a separator typed or pasted instead of the hyphen is the same code
  for (const typed of ['MK 1065', 'MK\u00a01065', 'MK\u20131065', 'MK_1065', 'MK.1065', 'MK1065']) {
    assert.deepEqual(orderCodeTerms(typed), ['MK-001065', '1065'], `${typed} is MK-001065`);
  }
  // Arabic-Indic digits, which an Arabic keyboard types, are the digits the
  // database stores
  assert.deepEqual(orderCodeTerms('MK-\u0661\u0660\u0666\u0665'), ['MK-001065', '1065']);
  assert.deepEqual(orderCodeTerms('\u0661\u0660\u0666\u0665'), ['1065']);
  // a short number is not a partial code: MK-1 is order 1, and a bare %1% would
  // answer most of the trail with nothing saying why
  assert.deepEqual(orderCodeTerms('MK-1'), ['MK-000001']);
  assert.deepEqual(orderCodeTerms('MK-10'), ['MK-000010']);
  // a three-digit part still finds its rows
  assert.deepEqual(orderCodeTerms('MK-105'), ['MK-000105', '105']);
  // the two characters PostgREST reads as syntax in a value never reach the
  // expression, even when they are pasted around the code
  assert.deepEqual(orderCodeTerms('"MK-1065"'), ['MK-001065', '1065']);
  assert.deepEqual(orderCodeTerms('MK-1065.'), ['MK-001065', '1065']);
  assert.equal(actorTextTerm('  Mona  '), 'Mona');
});
