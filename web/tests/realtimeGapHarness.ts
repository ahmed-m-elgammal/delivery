// Shared fixtures for the realtime gap tests: a board whose reads the test
// answers by hand, in whatever order it chooses. Not a .test.ts file, so the
// runner does not treat it as a suite.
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
import type { SupabaseClient } from '@supabase/supabase-js';
import { createSupabaseOrdersRepository } from '../src/features/orders/data/supabase-orders-repository.ts';

export const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

export function stubDocument() {
  (globalThis as unknown as { document: unknown }).document = {
    visibilityState: 'visible',
    addEventListener() {},
    removeEventListener() {},
  };
}

export type ChangeHandler = (payload: { eventType: string; new: Record<string, unknown> }) => void;

/** A channel that records its handlers so the test can play the server's part. */
export function fakeChannel() {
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
export function rawCard(partId: string) {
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
export function board(partIds: string[]) {
  return {
    orders: partIds.map(rawCard),
    refused: [],
    today_sales_piasters: 0,
    is_busy: false,
    busy_until: null,
    server_time: '2026-12-18T06:00:00Z',
  };
}

export function clientWith(
  rpc: (name: string, args: unknown) => Promise<{ data: unknown; error: unknown }>,
) {
  const { channel, insert, subscribed } = fakeChannel();
  const client = { rpc, channel: () => channel, removeChannel: () => Promise.resolve('ok') };
  return { client: client as unknown as SupabaseClient, insert, subscribed };
}

/** A board whose reads the test answers by hand, in whatever order it chooses. */
export function heldHarness() {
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
