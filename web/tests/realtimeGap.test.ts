import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createSupabaseOrdersRepository } from '../src/features/orders/data/supabase-orders-repository.ts';
import {
  board,
  clientWith,
  flush,
  heldHarness,
  rawCard,
  stubDocument,
} from './realtimeGapHarness.ts';

test('the board paints from a snapshot without waiting for the confirmation', async () => {
  stubDocument();
  let rpcCalls = 0;
  const { client } = clientWith(() => {
    rpcCalls++;
    return Promise.resolve({ data: board(['p1']), error: null });
  });
  const snapshots: number[] = [];
  const stop = createSupabaseOrdersRepository(client).subscribe(
    { vendorId: 'v1', branchId: 'b1' },
    {
      onConnectionChange: () => {},
      onSnapshot: (b) => snapshots.push(b.orders.length),
      onOrderUpserted: () => {},
      onOrderRemoved: () => {},
    },
  );
  await flush();
  assert.equal(rpcCalls, 1, 'the first read must not wait for the socket');
  assert.deepEqual(snapshots, [1], 'the board must paint from that read');
  stop();
});

test('an order written before the first snapshot lands is applied exactly once', async () => {
  stubDocument();
  const { client, insert, subscribed } = clientWith((name) => {
    if (name === 'vendor_board') {
      // both reads were taken before the order existed
      return Promise.resolve({ data: board([]), error: null });
    }
    return Promise.resolve({ data: rawCard('p9'), error: null });
  });
  const upserted: string[] = [];
  let snapshots = 0;
  const stop = createSupabaseOrdersRepository(client).subscribe(
    { vendorId: 'v1', branchId: 'b1' },
    {
      onConnectionChange: () => {},
      onSnapshot: () => {
        snapshots++;
      },
      onOrderUpserted: (o) => upserted.push(o.partId),
      onOrderRemoved: () => {},
    },
  );
  // the order arrives while the first read is still open
  insert('p9');
  await flush();
  // and the confirmation's read lands after it, so the id is held by both reads
  subscribed();
  await flush();
  await flush();
  assert.equal(snapshots, 2, 'both reads painted or were considered');
  assert.deepEqual(upserted, ['p9'], 'the held order lands once, not once per read');
  stop();
});

test('an older read landing after the newer one cannot rewind the board', async () => {
  stubDocument();
  let releaseFirst: (value: { data: unknown; error: unknown }) => void = () => {};
  let reads = 0;
  const { client, subscribed } = clientWith((name) => {
    if (name === 'vendor_board') {
      reads++;
      if (reads === 1) {
        // the paint read, held open so the reconcile read finishes first
        return new Promise((resolve) => {
          releaseFirst = resolve;
        });
      }
      return Promise.resolve({ data: board(['p1', 'p2']), error: null });
    }
    return Promise.resolve({ data: rawCard('p1'), error: null });
  });
  const painted: number[] = [];
  const stop = createSupabaseOrdersRepository(client).subscribe(
    { vendorId: 'v1', branchId: 'b1' },
    {
      onConnectionChange: () => {},
      onSnapshot: (b) => painted.push(b.orders.length),
      onOrderUpserted: () => {},
      onOrderRemoved: () => {},
    },
  );
  await flush();
  subscribed();
  await flush();
  assert.deepEqual(painted, [2], 'the newer read painted');
  // now the older read answers, with a board taken before p2 existed
  releaseFirst({ data: board(['p1']), error: null });
  await flush();
  await flush();
  assert.deepEqual(
    painted,
    [2],
    'an older read must not repaint the board with what it saw first',
  );
  stop();
});
