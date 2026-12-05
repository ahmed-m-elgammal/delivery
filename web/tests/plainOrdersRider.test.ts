// The orders list's plain line for one order. A ready delivery part on Marketak
// riders with nobody carrying it is the one case dispatch exists for, so it must
// not read as "moving, nobody is stuck on it".
import test from 'node:test';
import assert from 'node:assert/strict';
import { orderPlainKey } from '../src/features/admin-orders/presentation/plain-orders.ts';
import type { AdminOrderRow, OrderStatusStep } from '../src/features/admin-orders/domain/orders.ts';

const steps: OrderStatusStep[] = [
  { code: 'placed', labelKey: 's.placed', tone: 'neutral', isFinal: false },
  { code: 'preparing', labelKey: 's.preparing', tone: 'primary', isFinal: false },
  { code: 'ready', labelKey: 's.ready', tone: 'neutral', isFinal: false },
  { code: 'delivered', labelKey: 's.delivered', tone: 'success', isFinal: true },
];

function row(over: Partial<AdminOrderRow>): AdminOrderRow {
  return {
    id: 'o1',
    code: 'MK-AF1070',
    placedAt: '2026-12-05T09:00:00Z',
    statusCode: 'ready',
    waitingForRider: false,
    cancelReason: '',
    vendorNamesAr: ['متجر'],
    vendorNamesEn: ['Shop'],
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    totalPiasters: 10000,
    discountPiasters: 0,
    promoCode: '',
    paymentMethod: 'cash',
    itemCount: 2,
    itemPreview: [],
    customer: { name: 'C', phone: '+201000000000' },
    addressLine: 'Cairo',
    location: { lat: 30, lon: 31 },
    rider: null,
    needsConfirmationCall: false,
    ...over,
  };
}

const step = (code: string) => steps.find((s) => s.code === code);

test('ready delivery part on platform riders with no rider reads as needing a rider', () => {
  assert.equal(orderPlainKey(row({ waitingForRider: true }), step('ready')).key, 'admin.plain.orders.line.needsRider');
});

test('a ready part beside a part that is still cooking still reads as needing a rider', () => {
  // the order derives to preparing, so the card used to call this moving and the
  // bag nobody is carrying went unmentioned
  const mixed = row({ statusCode: 'preparing', waitingForRider: true });
  assert.equal(orderPlainKey(mixed, step('preparing')).key, 'admin.plain.orders.line.needsRider');
});

test('a server that predates the field keeps the old answer', () => {
  // undefined is "the server did not say", which is a web build ahead of 0102:
  // the line must not disappear, so the card answers the old way
  assert.equal(
    orderPlainKey(row({ waitingForRider: undefined }), step('ready')).key,
    'admin.plain.orders.line.needsRider',
  );
});

test('a server that says no is believed, even on a mixed order', () => {
  // the field is present and false. The old condition would have called a
  // mixed order ready-and-waiting off its status code alone, which is the bug
  // 0102 removed, so the field has to win over the fallback
  const mixed = row({ statusCode: 'preparing', waitingForRider: false });
  assert.equal(orderPlainKey(mixed, step('preparing')).key, 'admin.plain.orders.line.moving');
});

test('the reverse: the ready part has its rider and the cooking part has none', () => {
  // nothing is waiting: the one part that is ready is already carried, and the
  // part that is not ready cannot be waiting for a rider yet
  const assigned = row({ statusCode: 'preparing', waitingForRider: false, rider: { name: 'R', phone: '+201111111111' } });
  assert.equal(orderPlainKey(assigned, step('preparing')).key, 'admin.plain.orders.line.withRider');
});

test('a rider on one part does not hide the part that has none', () => {
  const mixed = row({ statusCode: 'preparing', waitingForRider: true, rider: { name: 'R', phone: '+201111111111' } });
  assert.equal(orderPlainKey(mixed, step('preparing')).key, 'admin.plain.orders.line.needsRider');
});

test('the same part with a rider reads as with the rider', () => {
  const withRider = row({ rider: { name: 'R', phone: '+201111111111' } });
  assert.equal(orderPlainKey(withRider, step('ready')).key, 'admin.plain.orders.line.withRider');
});

test('a ready part the vendor carries itself is not waiting on us for a rider', () => {
  assert.equal(orderPlainKey(row({ deliveryMode: 'own_riders' }), step('ready')).key, 'admin.plain.orders.line.moving');
});

test('a ready pickup part is not waiting for a rider', () => {
  assert.equal(orderPlainKey(row({ fulfilment: 'pickup', location: null }), step('ready')).key, 'admin.plain.orders.line.moving');
});

test('a placed part is not yet ready, so it stays moving', () => {
  assert.equal(orderPlainKey(row({ statusCode: 'placed' }), step('placed')).key, 'admin.plain.orders.line.moving');
});

test('a finished part needs nothing', () => {
  assert.equal(orderPlainKey(row({ statusCode: 'delivered' }), step('delivered')).key, 'admin.plain.orders.line.done');
});
