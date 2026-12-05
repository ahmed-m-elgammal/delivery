import assert from 'node:assert/strict';
import { test } from 'node:test';
import { applyUpsert, layoutBoard } from '../src/features/admin-board/domain/board.ts';
import type { AdminOrderRow, OrderStatusStep } from '../src/features/admin-orders/domain/orders.ts';

const step = (code: string, isFinal = false): OrderStatusStep => ({
  code,
  labelKey: code,
  tone: 'neutral',
  isFinal,
});
const steps = [step('placed'), step('preparing'), step('delivered', true)];

const row = (id: string, statusCode: string, placedAt = '2026-12-04T10:00:00'): AdminOrderRow => ({
  id,
  code: id,
  placedAt,
  statusCode,
  vendorNamesAr: [],
  vendorNamesEn: [],
  fulfilment: 'delivery',
  deliveryMode: 'platform_riders',
  totalPiasters: 0,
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

test('one column per non-final step, oldest order first', () => {
  const layout = layoutBoard(steps, [
    row('new', 'placed', '2026-12-04T10:30:00'),
    row('old', 'placed', '2026-12-04T09:00:00'),
    row('cook', 'preparing'),
  ]);
  assert.deepEqual(layout.columns.map((c) => c.step.code), ['placed', 'preparing']);
  assert.deepEqual(layout.columns[0]?.rows.map((r) => r.id), ['old', 'new']);
});

test('an order in a step the board does not know is shown, not dropped', () => {
  const layout = layoutBoard(steps, [row('x', 'mystery')]);
  assert.deepEqual(layout.unplaced.map((r) => r.id), ['x']);
});

test('final-status rows never reach a column or the leftover list', () => {
  const layout = layoutBoard(steps, [row('done', 'delivered')]);
  assert.equal(layout.columns.every((c) => c.rows.length === 0), true);
  assert.equal(layout.unplaced.length, 0);
});

test('a live change moves the order; a final status removes it; new ids are added', () => {
  const start = [row('a', 'placed')];
  const moved = applyUpsert(start, row('a', 'preparing'), steps);
  assert.deepEqual(moved.map((r) => r.statusCode), ['preparing']);
  assert.equal(applyUpsert(moved, row('a', 'delivered'), steps).length, 0);
  assert.equal(applyUpsert(moved, row('b', 'placed'), steps).length, 2);
});

test('lateness never moves a card: a column stays in age order', () => {
  const layout = layoutBoard(steps, [
    row('oldest', 'placed', '2026-12-04T08:00:00'),
    row('late', 'placed', '2026-12-04T11:00:00'),
    row('fresh', 'placed', '2026-12-04T12:00:00'),
  ]);
  // the position follows the number printed on the card, so a late card keeps its place
  assert.deepEqual(layout.columns[0]!.rows.map((r) => r.id), ['oldest', 'late', 'fresh']);
});
