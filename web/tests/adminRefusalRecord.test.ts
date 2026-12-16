import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createRefusalApi } from '../src/features/admin-orders/data/refusal-api.ts';
import { canRefuse } from '../src/features/admin-orders/domain/order-actions.ts';
import type { AdminOrderRow, OrderStatusStep } from '../src/features/admin-orders/domain/orders.ts';

/**
 * The record action the admin board uses. It sent p_reason to a function that
 * takes p_reason_code (0215), so PostgREST answered PGRST202 and the panel
 * recorded nothing while showing a generic failure. Nothing caught it because
 * no test called the rpc.
 */
function fakeClient(rows: Array<{ rpc: string; args: Record<string, unknown> }>, data: unknown = null) {
  return {
    rpc: async (name: string, args: Record<string, unknown>) => {
      rows.push({ rpc: name, args });
      return { data, error: null };
    },
  } as unknown as SupabaseClient;
}

test('the record call sends the parameter names 0215 takes', async () => {
  const calls: Array<{ rpc: string; args: Record<string, unknown> }> = [];
  const api = createRefusalApi(fakeClient(calls));
  const result = await api.record('part-1', 'wrong_item', ' customer called ');
  assert.deepEqual(result, { ok: true });
  assert.equal(calls[0]?.rpc, 'admin_record_refusal');
  assert.deepEqual(calls[0]?.args, {
    p_part_id: 'part-1',
    p_reason_code: 'wrong_item',
    p_note: 'customer called',
  });
  // a blank note is null, not an empty string the server has to trim
  await api.record('part-1', 'wrong_item', '   ');
  assert.equal(calls[1]?.args.p_note, null);
});

test('the reasons offered are the ones an admin may record', async () => {
  const calls: Array<{ rpc: string; args: Record<string, unknown> }> = [];
  const api = createRefusalApi(
    fakeClient(calls, {
      reasons: [
        { code: 'wrong_item', name: { ar: 'صنف غلط', en: 'Wrong item' }, actors: ['admin', 'rider'] },
        { code: 'late_past_promise', name: { ar: 'متأخر', en: 'Late' }, actors: ['rider'] },
      ],
    }),
  );
  const reasons = await api.reasons();
  assert.deepEqual(
    reasons.map((reason) => reason.code),
    ['wrong_item'],
  );
  assert.equal(calls[0]?.rpc, 'admin_refusal_policy');
});

const STEPS: OrderStatusStep[] = [
  { code: 'placed', labelKey: 'admin.orders.step.placed', tone: 'warning', isFinal: false },
  { code: 'picked_up', labelKey: 'admin.orders.step.pickedUp', tone: 'primary', isFinal: false },
  { code: 'on_the_way', labelKey: 'admin.orders.step.onTheWay', tone: 'primary', isFinal: false },
  { code: 'ready_for_pickup', labelKey: 'admin.orders.step.readyForPickup', tone: 'primary', isFinal: false },
  { code: 'delivered', labelKey: 'admin.orders.step.delivered', tone: 'success', isFinal: true },
  { code: 'cancelled', labelKey: 'admin.orders.step.cancelled', tone: 'error', isFinal: true },
];

function row(overrides: Partial<AdminOrderRow>): AdminOrderRow {
  return {
    id: 'o-1',
    code: 'MK-000001',
    placedAt: '2026-12-16T10:00:00+02:00',
    statusCode: 'placed',
    vendorNamesAr: [],
    vendorNamesEn: [],
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    totalPiasters: 0,
    discountPiasters: 0,
    promoCode: null,
    paymentMethod: 'cash',
    customerName: 'Ali',
    customerPhone: null,
    addressLine: null,
    rider: null,
    needsConfirmationCall: false,
    ...overrides,
  } as AdminOrderRow;
}

test('a refusal is offered exactly where the server accepts one (0214:82-88)', () => {
  // delivery: picked up or on the way, and nothing else
  assert.equal(canRefuse(row({ statusCode: 'picked_up' }), STEPS), true);
  assert.equal(canRefuse(row({ statusCode: 'on_the_way' }), STEPS), true);
  for (const statusCode of ['placed', 'accepted', 'preparing', 'ready', 'delivered', 'cancelled']) {
    assert.equal(canRefuse(row({ statusCode }), STEPS), false, statusCode);
  }
  // pickup: the counter, and only there
  assert.equal(canRefuse(row({ fulfilment: 'pickup', statusCode: 'ready_for_pickup' }), STEPS), true);
  assert.equal(canRefuse(row({ fulfilment: 'pickup', statusCode: 'picked_up' }), STEPS), false);
  // a held order answers part_held, so it is not offered either
  assert.equal(canRefuse(row({ statusCode: 'on_the_way', needsConfirmationCall: true }), STEPS), false);
});
