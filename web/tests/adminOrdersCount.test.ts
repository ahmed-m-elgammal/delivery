// The orders list counts a narrowed list and not a plain one. 0136 counts any
// first page the search function serves, and its filters include a status on
// its own, so a status pill is a narrowing: the demo path and the shipped path
// must both report a total for it, and neither may report one for the plain
// read, which is the read that must stay cheap.
import './harness/register.mjs';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { pageOf } from '../src/features/admin-orders/domain/orders.ts';
import { NO_SEARCH } from '../src/features/admin-orders/domain/orders-search.ts';
import { createSupabaseAdminOrdersRepository } from '../src/features/admin-orders/data/supabase-orders-repository.ts';
import { ROWS } from './harness/drill.ts';

/** Answers each rpc with a canned payload and remembers what was asked. */
function fakeClient(payloads: Record<string, unknown>) {
  const calls: { name: string; args: Record<string, unknown> }[] = [];
  const client = {
    rpc: async (name: string, args: Record<string, unknown>) => {
      calls.push({ name, args });
      return { data: payloads[name] ?? { rows: [], nextCursor: null }, error: null };
    },
  };
  return { calls, client: client as never };
}

const query = (over: Partial<Parameters<typeof pageOf>[1]> = {}) => ({
  statusCode: null as string | null,
  cursor: null as string | null,
  size: 5,
  search: NO_SEARCH,
  ...over,
});

test('the demo path counts a status-only list and leaves the plain read without a count', () => {
  const delivered = ROWS.filter((row) => row.statusCode === 'delivered').length;
  const narrowed = pageOf(ROWS, query({ statusCode: 'delivered' }));
  assert.equal(narrowed.total, delivered, 'a status pill narrowed the list and got no count');

  const plain = pageOf(ROWS, query());
  assert.equal(plain.total, null, 'the plain read invented a count it does not take');
});

test('the shipped path sends a status-only list to the counting read', async () => {
  const { calls, client } = fakeClient({
    admin_orders_search: { rows: [], nextCursor: null, total: 42 },
    admin_orders_page: { rows: [], nextCursor: null },
  });
  const repository = createSupabaseAdminOrdersRepository(client);
  const page = await repository.page(query({ statusCode: 'delivered' }));

  assert.equal(calls.length, 1, 'one read per page');
  assert.equal(calls[0]!.name, 'admin_orders_search', 'a status-only list took the read that does not count');
  assert.equal(calls[0]!.args.p_status, 'delivered');
  assert.equal(calls[0]!.args.p_cursor, null);
  assert.equal(page.total, 42, 'the server counted and the list dropped the number');
});

test('the shipped path keeps the plain read, and a later page carries no count', async () => {
  const plain = fakeClient({ admin_orders_page: { rows: [], nextCursor: null } });
  const page = await createSupabaseAdminOrdersRepository(plain.client).page(query());
  assert.equal(plain.calls[0]!.name, 'admin_orders_page', 'the plain read is not the cheap one');
  assert.equal(page.total, null, 'the plain read reported a count');

  const later = fakeClient({ admin_orders_search: { rows: [], nextCursor: null } });
  const second = await createSupabaseAdminOrdersRepository(later.client).page(
    query({ statusCode: 'delivered', cursor: '2026-12-01T09:00:00+02:00|o1' }),
  );
  assert.equal(later.calls[0]!.name, 'admin_orders_search');
  assert.equal(later.calls[0]!.args.p_cursor, '2026-12-01T09:00:00+02:00|o1');
  assert.equal(second.total, null, 'a later page reported a total the server does not send');
});
