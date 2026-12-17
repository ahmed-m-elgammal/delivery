import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  boardStatus,
  isOnBoard,
  parseBoard,
  parseCard,
  type RawCard,
} from '../src/features/orders/domain/order-card.ts';

const card: RawCard = {
  part_id: 'fd540000-0000-4000-8000-000000000001',
  number: 'MK-1A2B3C',
  status: 'placed',
  total_piasters: '8500',
  placed_at: '2026-12-04T08:00:00Z',
  accept_deadline_at: '2026-12-04T08:02:00Z',
  accepted_at: null,
  prep_minutes: 20,
  area: ' El Salam St ',
  customer_name: 'Test Customer',
  customer_phone: '01099999991',
  item_count: 3,
  note: ' Ring twice ',
  lines: [
    { name_ar: 'شاورما', name_en: 'Shawarma', quantity: 2, note: 'No onions' },
    { name_ar: 'بيبسي', name_en: null, quantity: 1 },
  ],
  rider: null,
};

test('a placed part is a new card with numbers from the server', () => {
  const order = parseCard(card);
  assert.equal(order.status, 'new');
  assert.equal(order.totalPiasters, 8500);
  assert.equal(order.itemCount, 3);
  assert.equal(order.areaEn, 'El Salam St');
  assert.equal(order.acceptDeadlineAt, '2026-12-04T08:02:00Z');
  assert.deepEqual(order.customer, { name: 'Test Customer', phone: '01099999991' });
});

test('a line with one language falls back to the other', () => {
  const [, pepsi] = parseCard(card).lines;
  assert.equal(pepsi.nameEn, 'بيبسي');
  assert.equal(pepsi.nameAr, 'بيبسي');
});

test('the customer note and each line note come through the card (0233)', () => {
  const order = parseCard(card);
  assert.equal(order.note, 'Ring twice');
  assert.equal(order.lines[0]?.note, 'No onions');
  // a line the customer wrote nothing on is null, not ''
  assert.equal(order.lines[1]?.note, null);
});

test('a card from before 0233 reads no note, and a blank note reads null', () => {
  const { note: _dropped, ...withoutNote } = card;
  assert.equal(parseCard(withoutNote).note, null);
  assert.equal(parseCard({ ...card, note: '   ' }).note, null);
});

test('status codes map to the three columns', () => {
  assert.equal(boardStatus('placed'), 'new');
  assert.equal(boardStatus('accepted'), 'preparing');
  assert.equal(boardStatus('preparing'), 'preparing');
  assert.equal(boardStatus('ready'), 'ready');
  assert.equal(boardStatus('ready_for_pickup'), 'ready');
});

test('the board keeps a part until it is terminal', () => {
  // 0058: an own-rider part the vendor is delivering stays visible until it is
  // delivered, and a pickup part until the customer collects it.
  for (const code of [
    'placed',
    'accepted',
    'preparing',
    'ready',
    'ready_for_pickup',
    'picked_up',
    'on_the_way',
  ])
    assert.equal(isOnBoard(code), true, code);
  for (const code of ['rejected', 'cancelled', 'delivered', 'collected'])
    assert.equal(isOnBoard(code), false, code);
});

test('the two in-flight steps are the on-the-way column', () => {
  assert.equal(boardStatus('picked_up'), 'out');
  assert.equal(boardStatus('on_the_way'), 'out');
});

test('a rider and a missing customer parse without throwing', () => {
  const order = parseCard({
    ...card,
    status: 'ready',
    accept_deadline_at: null,
    customer_name: null,
    customer_phone: '  ',
    rider: { name: 'Hassan', phone: '01011111111', assigned_at: '2026-12-04T08:10:00Z' },
  });
  assert.equal(order.status, 'ready');
  assert.equal(order.rider?.nameEn, 'Hassan');
  assert.equal(order.rider?.phone, '01011111111');
  assert.deepEqual(order.customer, { name: null, phone: null });
});

test('the board carries today sales as a number', () => {
  const board = parseBoard({
    orders: [card],
    today_sales_piasters: '12000',
    server_time: '2026-12-04T08:00:30Z',
  });
  assert.equal(board.todaySalesPiasters, 12000);
  assert.equal(board.orders.length, 1);
});
