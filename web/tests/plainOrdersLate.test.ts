// The orders list's plain line against the stuck screen's rows. An order the
// stuck screen is showing as past its limit may not read here as "moving,
// nobody is stuck on it": same order, same moment, one answer.
import test from 'node:test';
import assert from 'node:assert/strict';
import { lateByCode, orderPlainKey } from '../src/features/admin-orders/presentation/plain-orders.ts';
import type { AdminOrderRow, OrderStatusStep } from '../src/features/admin-orders/domain/orders.ts';

const steps: OrderStatusStep[] = [
  { code: 'placed', labelKey: 's.placed', tone: 'warning', isFinal: false },
  { code: 'preparing', labelKey: 's.preparing', tone: 'primary', isFinal: false },
  { code: 'ready', labelKey: 's.ready', tone: 'primary', isFinal: false },
  { code: 'delivered', labelKey: 's.delivered', tone: 'success', isFinal: true },
];

function row(over: Partial<AdminOrderRow> = {}): AdminOrderRow {
  return {
    id: 'o1',
    code: 'MK-1BE23A',
    placedAt: '2026-12-05T06:56:00Z',
    statusCode: 'preparing',
    cancelReason: '',
    vendorNamesAr: ['ركنة كافيه'],
    vendorNamesEn: ['Cafe Corner'],
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    totalPiasters: 16000,
    discountPiasters: 0,
    promoCode: '',
    paymentMethod: 'cash',
    itemCount: 1,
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

test('an order past its limit names the clock and who it waits on', () => {
  const plain = orderPlainKey(row(), step('preparing'), { overMin: 234.9, waitingOn: 'vendor' });
  assert.equal(plain.key, 'admin.plain.orders.line.late.vendor');
  assert.deepEqual(plain.vars, { over: 234.9 });
});

test('the same order with nothing late still reads as moving', () => {
  assert.equal(orderPlainKey(row(), step('preparing')).key, 'admin.plain.orders.line.moving');
});

test('waiting on the customer and on the rider each get their own sentence', () => {
  assert.equal(
    orderPlainKey(row(), step('preparing'), { overMin: 30, waitingOn: 'customer' }).key,
    'admin.plain.orders.line.late.customer',
  );
  assert.equal(
    orderPlainKey(row({ statusCode: 'ready', rider: null }), step('ready'), {
      overMin: 15.1,
      waitingOn: 'rider',
    }).key,
    'admin.plain.orders.line.needsRider',
  );
});

test('a finished order is finished even when the stuck screen still lists it', () => {
  assert.equal(
    orderPlainKey(row({ statusCode: 'delivered' }), step('delivered'), {
      overMin: 9,
      waitingOn: 'vendor',
    }).key,
    'admin.plain.orders.line.done',
  );
});

test('the worst late part wins, and orders nobody flagged are left out', () => {
  const late = lateByCode([
    { orderCode: 'MK-1', stuckOverMin: 12.4, waitingOn: 'vendor' },
    { orderCode: 'MK-1', stuckOverMin: 40.2, waitingOn: 'rider' },
    { orderCode: 'MK-2', stuckOverMin: 3.1, waitingOn: 'customer' },
  ]);
  assert.deepEqual(late.get('MK-1'), { overMin: 40.2, waitingOn: 'rider' });
  assert.deepEqual(late.get('MK-2'), { overMin: 3.1, waitingOn: 'customer' });
  assert.equal(late.get('MK-3'), undefined);
  assert.equal(lateByCode([]).size, 0);
});
