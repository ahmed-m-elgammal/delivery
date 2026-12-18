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

test('an event that arrives while two reads are open is applied after both, once', async () => {
  stubDocument();
  const held: Array<(value: { data: unknown; error: unknown }) => void> = [];
  const { client, insert, subscribed } = clientWith((name) => {
    if (name === 'vendor_board') {
      return new Promise((resolve) => {
        held.push(resolve);
      });
    }
    return Promise.resolve({ data: rawCard('p9'), error: null });
  });
  // the order of what the board was told is the property, not the count: an
  // upsert applied before a read taken earlier is a row that read then wipes,
  // which is the missed-order bug wearing a passing test
  const seen: string[] = [];
  const stop = createSupabaseOrdersRepository(client).subscribe(
    { vendorId: 'v1', branchId: 'b1' },
    {
      onConnectionChange: () => {},
      onSnapshot: () => seen.push('snapshot'),
      onOrderUpserted: (o) => seen.push(`upsert:${o.partId}`),
      onOrderRemoved: () => {},
    },
  );
  await flush();
  subscribed();
  await flush();
  assert.equal(held.length, 2, 'both reads are open');
  insert('p9');
  await flush();
  assert.deepEqual(seen, [], 'nothing is applied while a read older than the event is open');
  // the reconcile read answers first, then the paint read
  held[1]({ data: board([]), error: null });
  await flush();
  held[0]({ data: board([]), error: null });
  await flush();
  await flush();
  assert.deepEqual(
    seen,
    ['snapshot', 'upsert:p9'],
    'the newer read paints and replays the held row; the older read is discarded '
      + 'rather than repainting, so nothing can wipe it',
  );
  stop();
});

test('a reconnect reads again and the newer read still wins', async () => {
  stubDocument();
  let reads = 0;
  const held: Array<(value: { data: unknown; error: unknown }) => void> = [];
  const { client, subscribed } = clientWith((name) => {
    if (name === 'vendor_board') {
      reads++;
      if (reads === 1) return Promise.resolve({ data: board(['p1']), error: null });
      // every later read is held, so the test decides which finishes first
      return new Promise((resolve) => {
        held.push(resolve);
      });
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
  // first confirmation, then the socket drops and comes back: the second
  // confirmation reads again, as it must, and that read is the newest
  subscribed();
  await flush();
  subscribed();
  await flush();
  assert.equal(held.length, 2, 'each confirmation reads once');
  // the reconnect read answers first, the earlier one last
  held[1]({ data: board(['p1', 'p2', 'p3']), error: null });
  await flush();
  held[0]({ data: board(['p1']), error: null });
  await flush();
  await flush();
  assert.deepEqual(
    painted,
    [1, 3],
    'the board keeps the reconnect read, and the older one does not rewind it',
  );
  stop();
});

test('an event that lands during a later snapshot is applied after it, not under it', async () => {
  // the case the paint-early change created: a second read can be open on its
  // own, and an event that lands while it is in flight must not be applied
  // before the answer that predates it arrives
  stubDocument();
  const h = heldHarness();
  await flush();
  h.held[0]({ data: board(['p1']), error: null });
  await flush();
  h.subscribed();
  await flush();
  assert.equal(h.boardReads(), 2);
  h.insert('p2');
  await flush();
  assert.deepEqual(h.seen, ['snapshot:1'], 'nothing lands while the read is in flight');
  h.held[1]({ data: board(['p1']), error: null });
  await flush();
  await flush();
  assert.deepEqual(h.seen, ['snapshot:1', 'snapshot:1', 'upsert:p2']);
  h.stop();
});

test('an event held by two open reads is applied once, after both', async () => {
  // the ordering, not the count: an implementation that kept one shared buffer
  // would still apply the row, and would lose it when the newer snapshot lands
  stubDocument();
  const h = heldHarness();
  await flush();
  h.subscribed();
  await flush();
  // the paint read answers, the reconcile read stays open
  h.held[0]({ data: board(['p1']), error: null });
  await flush();
  await flush();
  h.insert('p9');
  await flush();
  await flush();
  h.held[1]({ data: board(['p1']), error: null });
  await flush();
  await flush();
  assert.deepEqual(h.seen, ['snapshot:1', 'snapshot:1', 'upsert:p9']);
  assert.deepEqual(h.cardReads, ['p9'], 'the held id is read exactly once');
  h.stop();
});

test('a failing read still applies what it held, and does not block the older one', async () => {
  stubDocument();
  const h = heldHarness();
  await flush();
  h.subscribed();
  await flush();
  h.insert('p7');
  await flush();
  // the newer read fails
  h.held[1]({ error: { message: 'boom' }, data: null });
  await flush();
  await flush();
  // the older read then answers with a board that predates the event
  h.held[0]({ data: board(['p1']), error: null });
  await flush();
  await flush();
  assert.deepEqual(
    h.seen,
    ['snapshot:1', 'upsert:p7'],
    'the older read still paints, and the id the failed read held is applied',
  );
  assert.deepEqual(
    h.cardReads,
    ['p7'],
    'the held id is applied exactly once, not once per read that held it',
  );
  h.stop();
});

test('a failed read with nothing older open applies its own held ids', async () => {
  // the other half of the branch above: with no older read to hand the ids to,
  // the failed read must apply them itself or they are lost with it
  stubDocument();
  const h = heldHarness();
  await flush();
  // the paint read answers, so the only read left open is the reconcile one
  h.held[0]({ data: board(['p1']), error: null });
  await flush();
  h.subscribed();
  await flush();
  assert.equal(h.boardReads(), 2);
  h.insert('p7');
  await flush();
  h.held[1]({ error: { message: 'boom' }, data: null });
  await flush();
  await flush();
  assert.deepEqual(h.seen, ['snapshot:1', 'upsert:p7'], 'the id survives the failed read');
  assert.deepEqual(h.cardReads, ['p7'], 'and it is read once');
  h.stop();
});
