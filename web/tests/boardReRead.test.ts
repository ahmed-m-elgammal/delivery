// The slow re-read exists so a feed that stays subscribed and stops delivering
// cannot hide an order. A re-read that itself fails is the same failure, so it
// must move the board's own connection indicator instead of being swallowed:
// these two tests are the acceptance for that.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createSupabaseBoardRepository } from '../src/features/admin-board/data/supabase-board-repository.ts';
import { createSupabaseOrdersRepository } from '../src/features/orders/data/supabase-orders-repository.ts';

const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

// The repositories read document.visibilityState and listen for visibility
// changes; a browser supplies both, the test runner does not.
function stubDocument() {
  (globalThis as unknown as { document: unknown }).document = {
    visibilityState: 'visible',
    addEventListener() {},
    removeEventListener() {},
  };
}
const MINUTE = 60_000;

function fakeChannel() {
  let onState: (state: string) => void = () => {};
  const channel = {
    on(_kind: string, _filter: unknown, _handler: (payload: unknown) => void) {
      return channel;
    },
    subscribe(handler: (state: string) => void) {
      onState = handler;
      return channel;
    },
  };
  return { channel, subscribed: () => onState('SUBSCRIBED') };
}

test('admin board: a re-read that fails says offline, and a later one says live again', async (t) => {
  t.mock.timers.enable({ apis: ['setInterval'] });
  stubDocument();
  let failing = true;
  const client = {
    rpc: (name: string) =>
      Promise.resolve(
        name === 'admin_open_orders'
          ? failing
            ? { data: null, error: { message: 'boom' } }
            : { data: [], error: null }
          : { data: null, error: null },
      ),
  } as unknown as SupabaseClient;
  const { channel, subscribed } = fakeChannel();
  Object.assign(client, { channel: () => channel, removeChannel: () => Promise.resolve('ok') });

  const seen: string[] = [];
  const stop = createSupabaseBoardRepository(client).subscribe({
    onConnectionChange: (state) => seen.push(state),
    onSnapshot: () => seen.push('snapshot'),
    onUpsert: () => {},
  });
  subscribed();
  await flush();
  seen.length = 0;

  t.mock.timers.tick(MINUTE);
  await flush();
  assert.deepEqual(seen, ['offline'], 'a failing re-read must tell the board it is offline');

  failing = false;
  t.mock.timers.tick(MINUTE);
  await flush();
  assert.deepEqual(seen, ['offline', 'snapshot', 'live'], 'a re-read that works must put the board back to live');
  stop();
});

test('vendor board: a re-read that fails says reconnecting, and a later one says live again', async (t) => {
  t.mock.timers.enable({ apis: ['setInterval'] });
  stubDocument();
  let failing = true;
  const client = {
    rpc: (name: string) =>
      Promise.resolve(
        name === 'vendor_board'
          ? failing
            ? { data: null, error: { message: 'boom' } }
            : {
                data: {
                  orders: [],
                  refused: [],
                  today_sales_piasters: 0,
                  is_busy: false,
                  busy_until: null,
                  server_time: '2026-12-17T00:00:00Z',
                },
                error: null,
              }
          : { data: null, error: null },
      ),
  } as unknown as SupabaseClient;
  const { channel, subscribed } = fakeChannel();
  Object.assign(client, { channel: () => channel, removeChannel: () => Promise.resolve('ok') });

  const seen: string[] = [];
  const stop = createSupabaseOrdersRepository(client).subscribe(
    { vendorId: 'v1', branchId: 'b1' },
    {
      onConnectionChange: (state) => seen.push(state),
      onSnapshot: () => seen.push('snapshot'),
      onOrderUpserted: () => {},
      onOrderRemoved: () => {},
    },
  );
  subscribed();
  await flush();
  seen.length = 0;

  t.mock.timers.tick(MINUTE);
  await flush();
  assert.deepEqual(seen, ['reconnecting'], 'a failing re-read must mark the board stale');

  failing = false;
  t.mock.timers.tick(MINUTE);
  await flush();
  assert.deepEqual(seen, ['reconnecting', 'snapshot', 'live'], 'a re-read that works must clear it again');
  stop();
});

test('admin board: a snapshot that throws on SUBSCRIBED says offline instead of keeping live', async (t) => {
  t.mock.timers.enable({ apis: ['setInterval'] });
  stubDocument();
  const client = {
    rpc: (name: string) =>
      name === 'admin_open_orders'
        ? Promise.reject(new Error('network'))
        : Promise.resolve({ data: null, error: null }),
  } as unknown as SupabaseClient;
  const { channel, subscribed } = fakeChannel();
  Object.assign(client, { channel: () => channel, removeChannel: () => Promise.resolve('ok') });

  const seen: string[] = [];
  const stop = createSupabaseBoardRepository(client).subscribe({
    onConnectionChange: (state) => seen.push(state),
    onSnapshot: () => seen.push('snapshot'),
    onUpsert: () => {},
  });
  subscribed();
  await flush();
  assert.deepEqual(seen, ['connecting', 'live', 'offline'], 'a throwing connect snapshot must not leave the board live');
  stop();
});
