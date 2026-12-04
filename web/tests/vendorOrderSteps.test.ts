import assert from 'node:assert/strict';
import { test } from 'node:test';
import { nextVendorStep, parseBoard, parseCard, type RawCard } from '../src/features/orders/domain/order-card.ts';

const card = (over: Partial<RawCard> = {}): RawCard => ({
  part_id: 'fd740000-0000-4000-8000-000000000001',
  number: 'MK-1A2B3C',
  status: 'ready',
  fulfilment: 'delivery',
  delivery_mode: 'own_riders',
  total_piasters: 5000,
  placed_at: '2026-12-04T08:00:00Z',
  accept_deadline_at: null,
  accepted_at: '2026-12-04T08:05:00Z',
  prep_minutes: 20,
  area: 'El Salam St',
  customer_name: 'Test Customer',
  customer_phone: '01099999991',
  item_count: 1,
  lines: [{ name_ar: 'شاورما', name_en: 'Shawarma', quantity: 1 }],
  rider: null,
  ...over,
});

test('a card carries the flow it runs and whose rider delivers it', () => {
  const own = parseCard(card());
  assert.equal(own.fulfilment, 'delivery');
  assert.equal(own.deliveryMode, 'own_riders');
  assert.equal(own.statusCode, 'ready');

  const pickup = parseCard(card({ fulfilment: 'pickup', delivery_mode: null, status: 'ready_for_pickup' }));
  assert.equal(pickup.fulfilment, 'pickup');
  assert.equal(pickup.deliveryMode, null);
  assert.equal(pickup.status, 'ready');
});

test('a card with no mode on a delivery is not treated as the vendor rider', () => {
  const order = parseCard(card({ delivery_mode: null }));
  assert.equal(order.deliveryMode, null);
  assert.equal(nextVendorStep(order), null);
});

test('the vendor finishes its own delivery', () => {
  assert.equal(nextVendorStep(parseCard(card({ status: 'ready' }))), 'picked_up');
  assert.equal(nextVendorStep(parseCard(card({ status: 'picked_up' }))), 'on_the_way');
  assert.equal(nextVendorStep(parseCard(card({ status: 'on_the_way' }))), 'delivered');
  assert.equal(nextVendorStep(parseCard(card({ status: 'preparing' }))), null);
});

test('a platform rider part is not the vendor to move', () => {
  const platform = parseCard(card({ delivery_mode: 'platform_riders' }));
  assert.equal(nextVendorStep(platform), null);
  assert.equal(nextVendorStep(parseCard(card({ delivery_mode: 'platform_riders', status: 'on_the_way' }))), null);
});

test('a pickup part is collected only once it is ready', () => {
  const ready = parseCard(card({ fulfilment: 'pickup', delivery_mode: null, status: 'ready_for_pickup' }));
  assert.equal(nextVendorStep(ready), 'collected');
  const preparing = parseCard(card({ fulfilment: 'pickup', delivery_mode: null, status: 'preparing' }));
  assert.equal(nextVendorStep(preparing), null);
});

test('the board snapshot carries the pause the server holds', () => {
  const board = parseBoard({
    orders: [card()],
    today_sales_piasters: '12000',
    is_busy: true,
    busy_until: '2026-12-04T12:00:00Z',
    server_time: '2026-12-04T11:00:00Z',
  });
  assert.equal(board.isBusy, true);
  assert.equal(board.busyUntil, '2026-12-04T12:00:00Z');
  assert.equal(board.todaySalesPiasters, 12000);

  const open = parseBoard({ orders: [], today_sales_piasters: 0, server_time: '2026-12-04T11:00:00Z' });
  assert.equal(open.isBusy, false);
  assert.equal(open.busyUntil, null);
});
