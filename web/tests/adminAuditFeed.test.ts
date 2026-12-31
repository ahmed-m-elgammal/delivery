import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createSupabaseAuditRepository } from '../src/features/admin-audit/data/supabase-audit-repository.ts';
import { AuditError } from '../src/features/admin-audit/domain/audit.ts';

interface Call {
  table: string;
  columns?: string;
  filters: string[];
  /** True once the builder was asked for a page: a builder made and dropped sends nothing. */
  ranged?: boolean;
}

/**
 * A stand-in for the Supabase client that records which table each read hit.
 * The repository chains order/eq/gte/lte and awaits the result of range, so the
 * builder resolves both when ranged and when awaited directly (the users read).
 */
function fakeClient(tables: Record<string, unknown[]>, calls: Call[], errors: Record<string, { code?: string; message?: string }> = {}) {
  function builder(table: string) {
    const call: Call = { table, filters: [] };
    calls.push(call);
    const done = () =>
      errors[table]
        ? { data: null, error: errors[table], count: null }
        : { data: tables[table] ?? [], error: null, count: (tables[table] ?? []).length };
    const chain = {
      select(columns: string) {
        call.columns = columns;
        return chain;
      },
      order() {
        return chain;
      },
      eq(column: string, value: unknown) {
        call.filters.push(`eq ${column}=${String(value)}`);
        return chain;
      },
      gte(column: string, value: unknown) {
        call.filters.push(`gte ${column}=${String(value)}`);
        return chain;
      },
      lte(column: string, value: unknown) {
        call.filters.push(`lte ${column}=${String(value)}`);
        return chain;
      },
      in(column: string, values: unknown[]) {
        call.filters.push(`in ${column}=${values.join(',')}`);
        return chain;
      },
      ilike(column: string, pattern: string) {
        call.filters.push(`ilike ${column}=${pattern}`);
        return chain;
      },
      or(expression: string) {
        call.filters.push(`or ${expression}`);
        return chain;
      },
      limit() {
        return chain;
      },
      range() {
        call.ranged = true;
        return Promise.resolve(done());
      },
      then(resolve: (value: unknown) => unknown, reject?: (reason: unknown) => unknown) {
        return Promise.resolve(done()).then(resolve, reject);
      },
    };
    return chain;
  }
  return { from: (table: string) => builder(table) } as never;
}

const SETTLE_ROW = {
  id: 'audit:7',
  actor_id: 'admin-1',
  action: 'admin_settle',
  table_name: 'settlements',
  row_id: 'st-9',
  diff: { account_type: 'rider', account_id: 'r-3', amount: 12500 },
  at: '2026-12-05T09:00:00.000Z',
};

const SETTINGS_ROW = {
  id: 'settings:3',
  actor_id: 'admin-1',
  action: 'settings_changed',
  table_name: 'settings',
  row_id: 'commission_pct',
  diff: { old: 18, new: 22 },
  at: '2026-12-05T08:00:00.000Z',
};

test('the audit page reads the feed view, which carries audit rows and settings changes', async () => {
  const calls: Call[] = [];
  const client = fakeClient({ audit_feed: [SETTLE_ROW, SETTINGS_ROW], users: [{ id: 'admin-1', display_name: 'Nour', phone: null, email: null }] }, calls);
  const repository = createSupabaseAuditRepository(client);
  const page = await repository.list({ actorId: null, action: '', from: '', to: '', offset: 0, limit: 50 });

  assert.equal(calls[0].table, 'audit_feed');
  // order_code comes from the feed (0219), so the page never builds a code itself
  assert.equal(
    calls[0].columns,
    'id, actor_id, action, table_name, row_id, diff, at, order_code',
  );
  assert.ok(!calls.some((call) => call.table === 'audit_log'), 'the page must not read audit_log directly any more');

  assert.equal(page.rows.length, 2);
  assert.equal(page.rows[0].action, 'admin_settle');
  assert.equal(page.rows[0].id, 'audit:7');
  assert.equal(page.rows[0].actorName, 'Nour');
  assert.equal(page.rows[1].action, 'settings_changed');
  assert.equal(page.rows[1].id, 'settings:3');
  assert.deepEqual(page.rows[1].diff, { old: 18, new: 22 });
  assert.notEqual(page.rows[0].id, page.rows[1].id, 'a settings change and an audit row may share a number, so ids must not collide');
});

test('the feed is filtered and paged the same way the audit table was', async () => {
  const calls: Call[] = [];
  const client = fakeClient({ audit_feed: [], users: [] }, calls);
  const repository = createSupabaseAuditRepository(client);
  await repository.list({ actorId: 'admin-1', action: 'admin_payout', from: '2026-12-01', to: '2026-12-01', offset: 50, limit: 25 });

  const filters = calls[0].filters.join('; ');
  assert.match(filters, /eq actor_id=admin-1/);
  assert.match(filters, /eq action=admin_payout/);
  assert.match(filters, /gte at=/);
  assert.match(filters, /lte at=/);
});

test('a failed actor lookup fails the page instead of labelling every row unknown', async () => {
  // the trail loads; only the names read fails. Answering {} here left the page
  // showing every row as "Unknown admin" - a confident lie about who did what.
  const calls: Call[] = [];
  const client = fakeClient(
    { audit_feed: [SETTLE_ROW], users: [] },
    calls,
    { users: { code: '42501', message: 'permission denied for table users' } },
  );
  const repository = createSupabaseAuditRepository(client);

  await assert.rejects(
    () => repository.list({ actorId: null, action: '', from: '', to: '', offset: 0, limit: 50 }),
    (error: unknown) => error instanceof AuditError && error.code === 'failed',
  );
});

test('a names read the database refuses is not reported as being barred from the trail', async () => {
  // the admin is allowed to read the trail - it just came back. A 42501 from the
  // names read must not tell them they are not allowed to see the page.
  const calls: Call[] = [];
  const client = fakeClient(
    { audit_feed: [SETTLE_ROW], users: [] },
    calls,
    { users: { code: '42501', message: 'permission denied for table users' } },
  );
  const repository = createSupabaseAuditRepository(client);

  await assert.rejects(
    () => repository.list({ actorId: null, action: '', from: '', to: '', offset: 0, limit: 50 }),
    (error: unknown) => error instanceof AuditError && error.code !== 'notAllowed',
  );
});

test('every action the page can show has a label in both languages, so the filter can offer it', async () => {
  const { AUDIT_ACTIONS } = await import('../src/features/admin-audit/domain/audit.ts');
  const { enAudit } = await import('../src/i18n/en-audit.ts');
  const { arAudit } = await import('../src/i18n/ar-audit.ts');

  for (const code of ['admin_settle', 'admin_payout', 'settings_changed']) {
    assert.ok(AUDIT_ACTIONS.includes(code as never), `${code} must be filterable`);
  }
  for (const code of AUDIT_ACTIONS) {
    const key = `admin.audit.action.${code}`;
    assert.ok(enAudit[key]?.trim(), `${key} has no English label`);
    assert.ok(arAudit[key]?.trim(), `${key} has no Arabic label`);
  }
});

test('every detail the page can label has copy in both languages, so a settle row reads as words', async () => {
  const { DIFF_KEY_LABELS, REASON_LABELS, describeDiff } = await import('../src/features/admin-audit/domain/audit.ts');
  const { enAudit } = await import('../src/i18n/en-audit.ts');
  const { arAudit } = await import('../src/i18n/ar-audit.ts');

  const keys = [...Object.values(DIFF_KEY_LABELS), ...Object.values(REASON_LABELS)];
  assert.ok(keys.length > 0);
  for (const key of keys) {
    assert.ok(enAudit[key]?.trim(), `${key} has no English copy`);
    assert.ok(arAudit[key]?.trim(), `${key} has no Arabic copy`);
  }

  // the row a settle writes reads as words, not as the column names it came from
  const pairs = describeDiff({ account_type: 'rider', account_id: 'r-3', amount: 12500, method: 'cash' });
  // a settings change writes old and new, and reads as Before and After
  const settings = describeDiff({ old: 18, new: 22 });
  assert.deepEqual(
    settings.map((pair) => pair.keyLabelKey),
    ['admin.audit.key.old', 'admin.audit.key.new'],
  );
  for (const pair of pairs) {
    assert.ok(pair.keyLabelKey, `${pair.key} would show raw`);
    assert.ok(enAudit[pair.keyLabelKey as string]?.trim(), `${pair.key} has no label`);
  }
});

test('the Who box filters the feed by the admins its text matches', async () => {
  const calls: Call[] = [];
  const client = fakeClient(
    { audit_feed: [SETTLE_ROW], users: [{ id: 'admin-1' }] },
    calls,
  );
  const repository = createSupabaseAuditRepository(client);
  await repository.list({ actorId: null, actorText: 'nour', action: '', from: '', to: '', offset: 0, limit: 50 });

  // the text is turned into the admins it names, then the feed is narrowed to
  // them: the count PostgREST returns is then the count of what the box asked for
  const users = calls.find((call) => call.table === 'users');
  assert.ok(users, 'the text must be resolved against the admins');
  assert.match(users.filters.join('; '), /or .*display_name\.ilike\.%nour%/);

  const feed = calls.find((call) => call.table === 'audit_feed');
  assert.ok(feed);
  assert.match(feed.filters.join('; '), /in actor_id=admin-1/);
});

test('a name nobody has answers an empty page, not the whole trail', async () => {
  const calls: Call[] = [];
  const client = fakeClient({ audit_feed: [SETTLE_ROW], users: [] }, calls);
  const repository = createSupabaseAuditRepository(client);

  const page = await repository.list({ actorId: null, actorText: 'zzzz', action: '', from: '', to: '', offset: 0, limit: 50 });
  assert.equal(page.total, 0);
  assert.equal(page.rows.length, 0);
  // and no page is ever asked of the feed: there is nothing to ask it for
  const feed = calls.find((call) => call.table === 'audit_feed');
  assert.ok(!feed?.ranged);
});

test('a failed admins lookup fails the page instead of showing an empty trail', async () => {
  const calls: Call[] = [];
  const client = fakeClient(
    { audit_feed: [SETTLE_ROW], users: [] },
    calls,
    { users: { code: '57014', message: 'canceling statement due to statement timeout' } },
  );
  const repository = createSupabaseAuditRepository(client);

  await assert.rejects(
    () => repository.list({ actorId: null, actorText: 'nour', action: '', from: '', to: '', offset: 0, limit: 50 }),
    (error: unknown) => error instanceof AuditError && error.code === 'failed',
  );
});

test('the order box searches the padded code the database stores, from the short form and the bare digits', async () => {
  // 0134 stores the code as MK- plus the order number padded to six digits, so
  // MK-1065 is stored as MK-001065. The box is typed short, and it used to send
  // the short form alone: the pattern matched no stored code, the trail came
  // back empty with no error, and the admin was told nothing happened.
  const cases: [string, string][] = [
    ['MK-1065', 'or order_code.ilike.%MK-001065%,order_code.ilike.%1065%'],
    ['MK-001065', 'or order_code.ilike.%MK-001065%'],
    ['1065', 'or order_code.ilike.%1065%'],
    // a pasted dot or a non-breaking space is the same code, and nothing
    // PostgREST reads as syntax reaches the expression
    ['MK.1065', 'or order_code.ilike.%MK-001065%,order_code.ilike.%1065%'],
    ['MK\u00a01065', 'or order_code.ilike.%MK-001065%,order_code.ilike.%1065%'],
    // a stray dot or a quote never reaches the or() value
    ['MK-1065.', 'or order_code.ilike.%MK-001065%,order_code.ilike.%1065%'],
    ['"MK-1065"', 'or order_code.ilike.%MK-001065%,order_code.ilike.%1065%'],
  ];
  for (const [typed, expected] of cases) {
    const calls: Call[] = [];
    const client = fakeClient({ audit_feed: [SETTLE_ROW], users: [] }, calls);
    const repository = createSupabaseAuditRepository(client);
    await repository.list({ actorId: null, orderCode: typed, action: '', from: '', to: '', offset: 0, limit: 50 });

    const feed = calls.find((call) => call.table === 'audit_feed');
    assert.ok(feed);
    const search = feed.filters.find((filter) => filter.startsWith('or order_code.')) ?? '';
    assert.equal(search, expected, `${typed} must search the code the database stores`);
  }
});
test('one letter narrows nothing: neither box searches before it can', async () => {
  const calls: Call[] = [];
  const client = fakeClient({ audit_feed: [SETTLE_ROW], users: [] }, calls);
  const repository = createSupabaseAuditRepository(client);
  await repository.list({ actorId: null, actorText: 'm', orderCode: 'M', action: '', from: '', to: '', offset: 0, limit: 50 });

  const feed = calls.find((call) => call.table === 'audit_feed');
  assert.ok(feed);
  assert.deepEqual(feed.filters, []);
  // the admins read is the names lookup for the rows, not a text search: no
  // pattern was built from one letter
  const users = calls.find((call) => call.table === 'users');
  assert.ok(!(users?.filters ?? []).some((filter) => filter.startsWith('or ')));
});
