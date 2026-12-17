import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import {
  failureOf,
  mergeSteps,
  parseOrderRow,
  parseRiders,
  stepLabelKey,
} from '../src/features/admin-orders/data/order-row.ts';
import { createSupabaseAdminOrdersRepository } from '../src/features/admin-orders/data/supabase-orders-repository.ts';
import { createSupabaseBoardRepository } from '../src/features/admin-board/data/supabase-board-repository.ts';

const wire = {
  id: 'e6300000-0000-4000-8000-000000000001',
  code: 'MK-E63000',
  placedAt: '2026-12-04T08:00:00+00:00',
  statusCode: 'preparing',
  vendorNamesAr: ['مطعم'],
  vendorNamesEn: ['Diner'],
  fulfilment: 'delivery',
  deliveryMode: 'platform_riders',
  totalPiasters: 7500,
  discountPiasters: 2500,
  promoCode: 'WELCOME10',
  paymentMethod: 'cash',
  itemCount: 2,
  itemPreview: [{ nameAr: 'بيتزا', nameEn: 'Pizza', quantity: 2, note: 'no olives' }],
  customer: { name: 'Cust One', phone: '01000046101' },
  addressLine: '1 Nile St',
  location: { lat: 30.1, lon: 31.2 },
  rider: null,
  cancelReason: '',
  needsConfirmationCall: false,
};

test('a server row reads into the card shape', () => {
  const row = parseOrderRow(wire);
  assert.equal(row?.code, 'MK-E63000');
  assert.equal(row?.totalPiasters, 7500);
  assert.equal(row?.discountPiasters, 2500);
  assert.equal(row?.promoCode, 'WELCOME10');
  assert.deepEqual(row?.location, { lat: 30.1, lon: 31.2 });
  assert.equal(row?.rider, null);
  assert.equal(row?.itemPreview[0]?.nameAr, 'بيتزا');
});

test('a row without an id or time is dropped, an odd field falls back', () => {
  assert.equal(parseOrderRow({ ...wire, id: '' }), null);
  assert.equal(parseOrderRow(null), null);
  const row = parseOrderRow({ ...wire, fulfilment: 'drone', location: { lat: 'x' }, rider: { name: 'R', phone: '1' } });
  assert.equal(row?.fulfilment, 'delivery');
  assert.equal(row?.location, null);
  assert.deepEqual(row?.rider, { name: 'R', phone: '1' });
});

test('an order with no promo reads a zero discount and no code', () => {
  const row = parseOrderRow({ ...wire, discountPiasters: undefined, promoCode: null });
  assert.equal(row?.discountPiasters, 0);
  assert.equal(row?.promoCode, '');
});

test('the cancel reason comes back with the card, and reads empty when none', () => {
  assert.equal(parseOrderRow({ ...wire, cancelReason: 'customer called' })?.cancelReason, 'customer called');
  assert.equal(parseOrderRow(wire)?.cancelReason, '');
  assert.equal(parseOrderRow({ ...wire, cancelReason: null })?.cancelReason, '');
});

test('the order note and the line notes read into the card (0233)', () => {
  const row = parseOrderRow({ ...wire, note: ' Call on arrival ' });
  assert.equal(row?.note, 'Call on arrival');
  assert.equal(row?.itemPreview[0]?.note, 'no olives');
});

test('no note reads null, and a blank one is the same as none', () => {
  assert.equal(parseOrderRow(wire)?.note, null);
  assert.equal(parseOrderRow({ ...wire, note: '   ' })?.note, null);
  assert.equal(parseOrderRow({ ...wire, note: null })?.note, null);
  // a server without 0233 sends no note at all, and an old line carries none
  assert.equal(parseOrderRow({ ...wire, itemPreview: [{ nameAr: 'ب', nameEn: 'B', quantity: 1 }] })?.itemPreview[0]?.note, null);
});

test('riders read with their open order count', () => {
  const riders = parseRiders([{ id: 'r', name: 'A', phone: '1', online: true, activeOrders: '2' }]);
  assert.deepEqual(riders, [{ id: 'r', name: 'A', phone: '1', online: true, activeOrders: 2 }]);
  assert.deepEqual(parseRiders(null), []);
});

test('step label keys are camel case', () => {
  assert.equal(stepLabelKey('on_the_way'), 'admin.orders.step.onTheWay');
  assert.equal(stepLabelKey('ready_for_pickup'), 'admin.orders.step.readyForPickup');
  assert.equal(stepLabelKey('placed'), 'admin.orders.step.placed');
});

test('flows merge into one ordered list of steps', () => {
  const steps = mergeSteps([
    { code: 'placed', position: 10, is_terminal: false, kind: 'normal' },
    { code: 'placed', position: 10, is_terminal: false, kind: 'normal' },
    { code: 'delivered', position: 70, is_terminal: true, kind: 'normal' },
    { code: 'collected', position: 50, is_terminal: true, kind: 'normal' },
    { code: 'cancelled', position: 90, is_terminal: true, kind: 'cancel' },
    { code: 'accepted', position: 20, is_terminal: false, kind: 'normal' },
  ]);
  assert.deepEqual(steps.map((step) => step.code), ['placed', 'accepted', 'collected', 'delivered', 'cancelled']);
  assert.equal(steps[0]?.tone, 'warning');
  assert.equal(steps[1]?.tone, 'primary');
  assert.equal(steps[3]?.tone, 'success');
  assert.equal(steps[4]?.tone, 'error');
  assert.equal(steps[4]?.isFinal, true);
});

test('server error codes map to the card failures, never to server text', () => {
  assert.equal(failureOf({ message: 'admin_orders:rider_unavailable' }), 'riderUnavailable');
  assert.equal(failureOf({ message: 'admin_orders:already_picked_up' }), 'alreadyPickedUp');
  assert.equal(failureOf({ message: 'admin_orders:already_final' }), 'alreadyFinal');
  assert.equal(failureOf({ message: 'admin_orders:not_admin' }), 'notAllowed');
  assert.equal(failureOf({ message: 'admin_orders:not_assignable' }), 'notAllowed');
  assert.equal(failureOf({ message: 'boom', code: '42501' }), 'notAllowed');
  assert.equal(failureOf({ message: 'boom' }), 'unavailable');
  assert.equal(failureOf(null), 'unavailable');
});

function fakeClient(answers: Record<string, { data?: unknown; error?: { message: string } | null }>) {
  const calls: { name: string; args: unknown }[] = [];
  const client = {
    rpc: (name: string, args: unknown) => {
      calls.push({ name, args });
      const answer = answers[name] ?? {};
      return Promise.resolve({ data: answer.data ?? null, error: answer.error ?? null });
    },
  } as unknown as SupabaseClient;
  return { client, calls };
}

test('the repository sends the page query to admin_orders_page and keeps the cursor', async () => {
  const { client, calls } = fakeClient({
    admin_orders_page: { data: { rows: [wire], nextCursor: 'c|1' } },
  });
  const page = await createSupabaseAdminOrdersRepository(client).page({ statusCode: 'placed', cursor: null, size: 5 });
  assert.deepEqual(calls[0], { name: 'admin_orders_page', args: { p_status: 'placed', p_cursor: null, p_size: 5 } });
  assert.equal(page.rows.length, 1);
  assert.equal(page.nextCursor, 'c|1');
});

test('assign and cancel answer with the new row or a mapped failure', async () => {
  const ok = fakeClient({ admin_assign_rider: { data: { ...wire, rider: { name: 'R', phone: '1' } } } });
  const assigned = await createSupabaseAdminOrdersRepository(ok.client).assignRider('o', 'r');
  assert.equal(assigned.ok, true);
  assert.deepEqual(ok.calls[0]?.args, { p_order_id: 'o', p_rider_id: 'r' });
  const refused = fakeClient({ admin_cancel_order: { error: { message: 'admin_orders:already_final' } } });
  assert.deepEqual(await createSupabaseAdminOrdersRepository(refused.client).cancelOrder('o'), {
    ok: false,
    reason: 'alreadyFinal',
  });
  const unreadable = fakeClient({ admin_cancel_order: { data: { nope: true } } });
  assert.deepEqual(await createSupabaseAdminOrdersRepository(unreadable.client).cancelOrder('o'), {
    ok: false,
    reason: 'unavailable',
  });
});

test('cancel sends the admin reason, and an empty one still cancels', async () => {
  const ok = fakeClient({
    admin_cancel_order: { data: { ...wire, statusCode: 'cancelled', cancelReason: 'customer called' } },
  });
  const withReason = await createSupabaseAdminOrdersRepository(ok.client).cancelOrder('o', 'customer called');
  assert.deepEqual(ok.calls[0], {
    name: 'admin_cancel_order',
    args: { p_order_id: 'o', p_reason: 'customer called' },
  });
  assert.equal(withReason.ok ? withReason.row.cancelReason : null, 'customer called');
  // releasing a hold is its own RPC, and the card is replaced by what it answers
  const twice = fakeClient({ admin_confirm_order: { error: { message: 'admin_orders:already_confirmed' } } });
  assert.deepEqual(await createSupabaseAdminOrdersRepository(twice.client).confirmOrder('o', 'Confirmed by phone'), {
    ok: false,
    // not 'alreadyFinal': the order is open and moving, only the hold is gone
    reason: 'alreadyReleased',
  });

  const released = fakeClient({ admin_confirm_order: { data: { ...wire, needsConfirmationCall: false } } });
  const after = await createSupabaseAdminOrdersRepository(released.client).confirmOrder('o', 'Confirmed by phone');
  assert.deepEqual(released.calls[0], {
    name: 'admin_confirm_order',
    args: { p_order_id: 'o', p_note: 'Confirmed by phone' },
  });
  assert.equal(after.ok, true);
  assert.equal(after.ok && after.row.needsConfirmationCall, false);

  const blank = fakeClient({ admin_cancel_order: { data: { ...wire, statusCode: 'cancelled' } } });
  const noReason = await createSupabaseAdminOrdersRepository(blank.client).cancelOrder('o');
  assert.deepEqual(blank.calls[0], { name: 'admin_cancel_order', args: { p_order_id: 'o', p_reason: '' } });
  assert.equal(noReason.ok, true);
});

test('the board reads a snapshot when the channel connects, then one row per change', async () => {
  const { client } = fakeClient({
    admin_open_orders: { data: [wire] },
    admin_order_row: { data: { ...wire, statusCode: 'ready' } },
  });
  let onChange: (payload: unknown) => void = () => {};
  let onState: (state: string) => void = () => {};
  const removed: unknown[] = [];
  const channel = {
    on(_kind: string, _filter: unknown, handler: (payload: unknown) => void) {
      onChange = handler;
      return channel;
    },
    subscribe(handler: (state: string) => void) {
      onState = handler;
      return channel;
    },
  };
  Object.assign(client, {
    channel: () => channel,
    removeChannel: (c: unknown) => {
      removed.push(c);
      return Promise.resolve('ok');
    },
  });
  const seen: string[] = [];
  const stop = createSupabaseBoardRepository(client).subscribe({
    onConnectionChange: (state) => seen.push(state),
    onSnapshot: (rows) => seen.push(`snapshot:${rows.length}`),
    onUpsert: (row) => seen.push(`upsert:${row.statusCode}`),
  });
  onState('SUBSCRIBED');
  onChange({ new: { id: wire.id } });
  onChange({ new: null });
  await new Promise((resolve) => setTimeout(resolve, 0));
  onState('CLOSED');
  stop();
  onState('SUBSCRIBED');
  assert.deepEqual(seen, ['connecting', 'live', 'snapshot:1', 'upsert:ready', 'offline']);
  assert.equal(removed.length, 1);
});
