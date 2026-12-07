import assert from 'node:assert/strict';
import { test } from 'node:test';
import { pageOf, vendorLabel, type AdminOrderRow } from '../src/features/admin-orders/domain/orders.ts';

const row = (id: string, placedAt: string, statusCode = 'placed'): AdminOrderRow => ({
  id,
  code: id,
  placedAt,
  statusCode,
  vendorNamesAr: ['أ', 'ب'],
  vendorNamesEn: ['A', 'B'],
  fulfilment: 'delivery',
  deliveryMode: 'platform_riders',
  totalPiasters: 1000,
  discountPiasters: 0,
  promoCode: '',
  paymentMethod: 'cash',
  itemCount: 1,
  itemPreview: [],
  customer: { name: 'n', phone: '0100' },
  addressLine: 'a',
  location: null,
  rider: null,
  cancelReason: '',
  needsConfirmationCall: false,
});

const rows = [
  row('a', '2026-12-04T10:00:00'),
  row('b', '2026-12-04T11:00:00', 'delivered'),
  row('c', '2026-12-04T09:00:00'),
  row('d', '2026-12-04T11:00:00'),
];

test('newest first, ties broken by id', () => {
  const page = pageOf(rows, { statusCode: null, cursor: null, size: 10 });
  assert.deepEqual(page.rows.map((r) => r.id), ['d', 'b', 'a', 'c']);
  assert.equal(page.nextCursor, null);
});

test('pages follow the cursor with no gaps or repeats', () => {
  const first = pageOf(rows, { statusCode: null, cursor: null, size: 3 });
  assert.deepEqual(first.rows.map((r) => r.id), ['d', 'b', 'a']);
  assert.notEqual(first.nextCursor, null);
  const second = pageOf(rows, { statusCode: null, cursor: first.nextCursor, size: 3 });
  assert.deepEqual(second.rows.map((r) => r.id), ['c']);
  assert.equal(second.nextCursor, null);
});

test('a cursor row that has since gone does not restart the list or repeat a page', () => {
  const first = pageOf(rows, { statusCode: null, cursor: null, size: 2 });
  const without = rows.filter((r) => r.id !== first.rows[1]?.id);
  const second = pageOf(without, { statusCode: null, cursor: first.nextCursor, size: 2 });
  assert.deepEqual(second.rows.map((r) => r.id), ['a', 'c']);
});

test('a cursor that cannot be read gives an empty page', () => {
  const page = pageOf(rows, { statusCode: null, cursor: 'garbage', size: 2 });
  assert.deepEqual(page, { rows: [], nextCursor: null, total: null });
});

test('a page that ends exactly on the last row has no next cursor', () => {
  assert.equal(pageOf(rows, { statusCode: null, cursor: null, size: 4 }).nextCursor, null);
});

test('status filter applies before paging', () => {
  const page = pageOf(rows, { statusCode: 'placed', cursor: null, size: 2 });
  assert.deepEqual(page.rows.map((r) => r.id), ['d', 'a']);
  assert.notEqual(page.nextCursor, null);
});

test('vendor label joins multi-vendor orders in the locale separator', () => {
  assert.equal(vendorLabel(rows[0] as AdminOrderRow, 'en'), 'A, B');
  assert.equal(vendorLabel(rows[0] as AdminOrderRow, 'ar'), 'أ، ب');
});
