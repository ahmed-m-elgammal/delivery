// The board's order of operations. Two things are being pinned here:
//
// 1. It paints from a snapshot without waiting for the socket to confirm. A
//    vendor staring at an empty board while the subscription settles is worse
//    than the bug this code fixes, and in the stall that produced the failing
//    nightly it is the difference between seeing the board and not.
// 2. An order written inside a window is still applied exactly once. There are
//    two such windows: before the first snapshot lands, and during any later
//    snapshot, since a snapshot is a read at one moment and an event that lands
//    after that moment would otherwise be overwritten by the older read.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createSupabaseOrdersRepository } from '../src/features/orders/data/supabase-orders-repository.ts';

const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

function stubDocument() {
  (globalThis as unknown as { document: unknown }).document = {
    visibilityState: 'visible',
    addEventListener() {},
    removeEventListener() {},
  };
}

type ChangeHandler = (payload: { eventType: string; new: Record<string, unknown> }) => void;

/** A channel that records its handlers so the test can play the server's part. */
function fakeChannel() {
  const changes: ChangeHandler[] = [];
  let onState: (state: string) => void = () => {};
  const channel = {
    on(_kind: string, _filter: unknown, handler: ChangeHandler) {
      changes.push(handler);
      return channel;
    },
    subscribe(handler: (state: string) => void) {
      onState = handler;
      return channel;
    },
  };
  return {
    channel,
    // the row the server would send for a part that changed
    insert: (id: string) => changes.forEach((h) => h({ eventType: 'INSERT', new: { id } })),
    subscribed: () => onState('SUBSCRIBED'),
  };
}

/** One part row, in the shape the board and the card read both return. */
function rawCard(partId: string) {
  return {
    part_id: partId,
    number: '1042',
    status: 'placed',
    total_piasters: 9500,
    placed_at: '2026-12-18T06:00:00Z',
    accept_deadline_at: null,
    accepted_at: null,
    prep_minutes: null,
    area: 'Al Arish',
    customer_name: 'Mona',
    customer_phone: '+201000000009',
    item_count: 2,
    lines: [{ name_ar: 'شاورما', name_en: 'Shawarma', quantity: 1 }],
    rider: null,
  };
}

/** A raw vendor_board payload with the cards the test cares about. */
function board(partIds: string[]) {
  return {
    orders: partIds.map(rawCard),
    refused: [],
    today_sales_piasters: 0,
    is_busy: false,
    busy_until: null,
    server_time: '2026-12-18T06:00:00Z',
  };
}

function clientWith(
  rpc: (name: string, args: unknown) => Promise<{ data: unknown; error: unknown }>,
) {
  const { channel, insert, subscribed } = fakeChannel();
  const client = { rpc, channel: () => channel, removeChannel: () => Promise.resolve('ok') };
  return { client: client as unknown as SupabaseClient, insert, subscribed };
}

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

/** A board whose reads the test answers by hand, in whatever order it chooses. */
function heldHarness() {
  const held: Array<(value: { data: unknown; error: unknown }) => void> = [];
  const cardReads: string[] = [];
  const seen: string[] = [];
  let boardReads = 0;
  const { client, insert, subscribed } = clientWith((name, args) => {
    if (name === 'vendor_board') {
      boardReads++;
      return new Promise((resolve) => {
        held[boardReads - 1] = resolve;
      });
    }
    const partId = (args as { p_part_id: string }).p_part_id;
    cardReads.push(partId);
    return Promise.resolve({ data: rawCard(partId), error: null });
  });
  const stop = createSupabaseOrdersRepository(client).subscribe(
    { vendorId: 'v1', branchId: 'b1' },
    {
      onConnectionChange: () => {},
      onSnapshot: (b) => seen.push(`snapshot:${b.orders.length}`),
      onOrderUpserted: (o) => seen.push(`upsert:${o.partId}`),
      onOrderRemoved: (partId) => seen.push(`removed:${partId}`),
    },
  );
  return { held, insert, subscribed, stop, seen, cardReads, boardReads: () => boardReads };
}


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
  assert.ok(h.cardReads.includes('p7'), 'the held id is not dropped with the failed read');
  h.stop();
});
