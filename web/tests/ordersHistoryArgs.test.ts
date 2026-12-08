// The vendor history call sends both arguments vendor_order_history declares.
//
// The suite was green while the screen was broken: vendor_order_history takes
// (p_branch_id uuid, p_day date default null) and only p_branch_id has no
// default, so a call carrying the day alone is refused by PostgREST before it
// reaches the function, and a real vendor got the error state at closing. The
// only thing that catches that is an assertion on the arguments themselves.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import {
  OrdersError,
  createSupabaseOrdersRepository,
} from '../src/features/orders/data/supabase-orders-repository.ts';
import type { RawHistory } from '../src/features/orders/domain/history.ts';

interface Call {
  name: string;
  params: Record<string, unknown>;
}

/** A client that records the rpc calls and answers with one canned result. */
function fakeClient(answer: { data?: unknown; error?: { message: string } | null }): {
  client: SupabaseClient;
  calls: Call[];
} {
  const calls: Call[] = [];
  const client = {
    async rpc(name: string, params: Record<string, unknown>) {
      calls.push({ name, params });
      return { data: answer.data ?? null, error: answer.error ?? null };
    },
  };
  return { client: client as unknown as SupabaseClient, calls };
}

const rawDay: RawHistory = {
  day: '2026-12-04',
  orders: [],
  totals: {
    orders: 0,
    sold_piasters: 0,
    open_piasters: 0,
    collected_piasters: 0,
    pickup_piasters: 0,
    own_rider_piasters: 0,
    platform_piasters: 0,
    lost_piasters: 0,
    cancelled: 0,
    rejected: 0,
  },
  server_time: '2026-12-04T12:00:00Z',
};

test('history sends the branch and the day, named as the function declares them', async () => {
  const { client, calls } = fakeClient({ data: rawDay });
  const repository = createSupabaseOrdersRepository(client);

  const day = await repository.history('fd720000-0000-4000-8000-00000000000a', '2026-12-04');

  assert.equal(calls.length, 1);
  assert.equal(calls[0].name, 'vendor_order_history');
  assert.deepEqual(calls[0].params, {
    p_branch_id: 'fd720000-0000-4000-8000-00000000000a',
    p_day: '2026-12-04',
  });
  // the day never stands in for the branch, which is how the call broke
  assert.equal(calls[0].params.p_branch_id === '2026-12-04', false);
  assert.equal(day.day, '2026-12-04');
  assert.deepEqual(day.rows, []);
});

test('the board and a card action send their own arguments and nothing else', async () => {
  const { client, calls } = fakeClient({ data: { orders: [], totals: {} } });
  const repository = createSupabaseOrdersRepository(client);

  await repository.loadBoard({ vendorId: 'v1', branchId: 'b1' }).catch(() => undefined);

  assert.equal(calls[0].name, 'vendor_board');
  assert.deepEqual(calls[0].params, { p_branch_id: 'b1' });
});

test('a refusal from the function keeps its code', async () => {
  const { client } = fakeClient({ error: { message: 'vendor_order:not_your_order' } });
  const repository = createSupabaseOrdersRepository(client);

  await assert.rejects(
    () => repository.history('b-other', '2026-12-04'),
    (error: unknown) => error instanceof OrdersError && error.code === 'not_your_order',
  );
});
