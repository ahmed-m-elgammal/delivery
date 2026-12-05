// The orders list's plain line against the stuck screen's rows. An order the
// stuck screen is showing as past its limit may not read here as "moving,
// nobody is stuck on it": same order, same moment, one answer. The minutes are
// carried forward to the live clock, so a card left open does not freeze them.
import test from 'node:test';
import assert from 'node:assert/strict';
import {
  lateByCode,
  lateMinutesNow,
  lateMinutesPhrase,
  orderPlainKey,
} from '../src/features/admin-orders/presentation/plain-orders.ts';
import type { AdminOrderRow, OrderStatusStep } from '../src/features/admin-orders/domain/orders.ts';
import { ar } from '../src/i18n/ar.ts';
import { en } from '../src/i18n/en.ts';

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
    waitingForRider: false,
    needsConfirmationCall: false,
    ...over,
  };
}

const step = (code: string) => steps.find((s) => s.code === code);
const AS_OF = '2026-12-05T09:00:00Z';
const at = (iso: string) => new Date(iso).getTime();

test('an order past its limit names the side it waits on and carries the minutes it is given', () => {
  const plain = orderPlainKey(row(), step('preparing'), { over: '235', minutes: 235, waitingOn: 'vendor' });
  assert.equal(plain.key, 'admin.plain.orders.line.late.vendor');
  assert.deepEqual(plain.vars, { over: '235' });
});

test('the same order with nothing late still reads as moving', () => {
  assert.equal(orderPlainKey(row(), step('preparing')).key, 'admin.plain.orders.line.moving');
});

test('the customer and the rider each get their own sentence', () => {
  assert.equal(
    orderPlainKey(row(), step('preparing'), { over: '30', minutes: 30, waitingOn: 'customer' }).key,
    'admin.plain.orders.line.late.customer',
  );
  assert.equal(
    orderPlainKey(row({ statusCode: 'ready', rider: null, waitingForRider: true }), step('ready'), {
      over: '15',
      minutes: 15,
      waitingOn: 'rider',
    }).key,
    'admin.plain.orders.line.needsRider',
  );
});

test('a finished order is finished even when the stuck screen still lists it', () => {
  assert.equal(
    orderPlainKey(row({ statusCode: 'delivered' }), step('delivered'), {
      over: '9',
      minutes: 9,
      waitingOn: 'vendor',
    }).key,
    'admin.plain.orders.line.done',
  );
});

test('the minutes move with the clock instead of freezing at the payload', () => {
  const late = { overMin: 234.9, waitingOn: 'vendor' as const, asOf: AS_OF };
  assert.equal(lateMinutesNow(late, at(AS_OF)), 234.9);
  assert.equal(lateMinutesNow(late, at(AS_OF) + 60_000), 235.9);
  assert.equal(lateMinutesNow(late, at(AS_OF) + 30 * 60_000), 264.9);
  // a clock that runs behind the payload may not make an order less late
  assert.equal(lateMinutesNow(late, at(AS_OF) - 60_000), 234.9);
});

test('the worst late part wins, and orders nobody flagged are left out', () => {
  const late = lateByCode(
    [
      { orderCode: 'MK-1', stuckOverMin: 12.4, waitingOn: 'vendor' },
      { orderCode: 'MK-1', stuckOverMin: 40.2, waitingOn: 'rider' },
      { orderCode: 'MK-2', stuckOverMin: 3.1, waitingOn: 'customer' },
    ],
    AS_OF,
  );
  assert.deepEqual(late.get('MK-1'), { overMin: 40.2, waitingOn: 'rider', asOf: AS_OF });
  assert.deepEqual(late.get('MK-2'), { overMin: 3.1, waitingOn: 'customer', asOf: AS_OF });
  assert.equal(late.get('MK-3'), undefined);
  assert.equal(lateByCode([], AS_OF).size, 0);
});

test('one minute is a minute, not "1 minutes", in both languages', () => {
  // the real dictionaries, not a copy: editing branch.minutes.one must fail here
  const t = (source: Record<string, string>) => (key: string, vars: Record<string, string | number> = {}) =>
    (source[key] ?? key).replace(/\{(\w+)\}/g, (_all, name: string) => String(vars[name] ?? ''));
  const enT = t(en);
  const arT = t(ar);
  // the selection happens where the card formats its line, so it is asserted here
  assert.equal(lateMinutesPhrase(1, 'en', enT), '1 minute');
  assert.equal(lateMinutesPhrase(2, 'en', enT), '2 minutes');
  assert.equal(lateMinutesPhrase(3, 'en', enT), '3 minutes');
  assert.equal(lateMinutesPhrase(11, 'en', enT), '11 minutes');
  assert.equal(lateMinutesPhrase(1, 'ar', arT), 'دقيقة واحدة');
  assert.equal(lateMinutesPhrase(2, 'ar', arT), 'دقيقتين');
  assert.equal(lateMinutesPhrase(3, 'ar', arT), '3 دقايق');
  assert.equal(lateMinutesPhrase(12, 'ar', arT), '12 دقيقة');
});
