import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { AdminOrderRow, OrderStatusStep } from '../src/features/admin-orders/domain/orders.ts';
import {
  oldestOpen,
  orderPlainKey,
  statusCounts,
} from '../src/features/admin-orders/presentation/plain-orders.ts';

const steps: OrderStatusStep[] = [
  { code: 'placed', labelKey: 's.placed', tone: 'warning', isFinal: false },
  { code: 'accepted', labelKey: 's.accepted', tone: 'primary', isFinal: false },
  { code: 'delivered', labelKey: 's.delivered', tone: 'success', isFinal: true },
  { code: 'cancelled', labelKey: 's.cancelled', tone: 'error', isFinal: true },
];

function order(id: string, over: Partial<AdminOrderRow> = {}): AdminOrderRow {
  return {
    id,
    code: `code-${id}`,
    placedAt: '2026-12-04T18:00:00Z',
    statusCode: 'accepted',
    vendorNamesAr: ['أبو طارق'],
    vendorNamesEn: ['Abu Tarek'],
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    totalPiasters: 12_000,
    discountPiasters: 0,
    promoCode: '',
    paymentMethod: 'cash',
    itemCount: 2,
    itemPreview: [],
    customer: { name: 'Mona', phone: '+201000000001' },
    addressLine: 'Somewhere',
    location: null,
    rider: { name: 'Karim', phone: '+201000000002' },
    cancelReason: '',
    needsConfirmationCall: false,
    ...over,
  };
}

test('the status counts leave out empty steps and put the biggest group first', () => {
  const rows = [
    order('a', { statusCode: 'placed' }),
    order('b', { statusCode: 'placed' }),
    order('c', { statusCode: 'delivered' }),
  ];
  const counts = statusCounts(rows, steps);
  assert.deepEqual(counts.map((row) => [row.code, row.count]), [['placed', 2], ['delivered', 1]]);
});

test('the oldest open order skips finished ones', () => {
  const rows = [
    order('old-done', { statusCode: 'delivered', placedAt: '2026-12-04T10:00:00Z' }),
    order('open-new', { statusCode: 'placed', placedAt: '2026-12-04T17:00:00Z' }),
    order('open-old', { statusCode: 'accepted', placedAt: '2026-12-04T11:00:00Z' }),
  ];
  assert.equal(oldestOpen(rows, steps)?.id, 'open-old');
});

test('a page with only finished orders has nobody waiting', () => {
  assert.equal(oldestOpen([order('a', { statusCode: 'delivered' })], steps), null);
});

test('a call the customer needs is called out before anything else', () => {
  assert.equal(
    orderPlainKey(order('a', { needsConfirmationCall: true, statusCode: 'delivered' }), steps[2]).key,
    'admin.plain.orders.line.needsYou',
  );
});

test('finished orders read as done or stopped, open ones as moving or with a rider', () => {
  assert.equal(orderPlainKey(order('a'), steps[2]).key, 'admin.plain.orders.line.done');
  assert.equal(orderPlainKey(order('b'), steps[3]).key, 'admin.plain.orders.line.stopped');
  assert.equal(orderPlainKey(order('c', { rider: null }), steps[1]).key, 'admin.plain.orders.line.moving');
  assert.equal(orderPlainKey(order('d'), steps[1]).key, 'admin.plain.orders.line.withRider');
  assert.equal(orderPlainKey(order('e'), steps[0]).key, 'admin.plain.orders.line.needsYou');
});
