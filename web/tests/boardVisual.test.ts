import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { AdminOrderRow, OrderStatusStep } from '../src/features/admin-orders/domain/orders.ts';
import type { BoardLayout } from '../src/features/admin-board/domain/board.ts';
import {
  boardCounts,
  boardRows,
  columnPlainKey,
  longestWaiting,
} from '../src/features/admin-board/presentation/plain-board.ts';

const steps: OrderStatusStep[] = [
  { code: 'placed', labelKey: 's.placed', tone: 'warning', isFinal: false },
  { code: 'preparing', labelKey: 's.preparing', tone: 'primary', isFinal: false },
  { code: 'cancelled', labelKey: 's.cancelled', tone: 'error', isFinal: true },
];

function order(id: string, placedAt: string): AdminOrderRow {
  return {
    id,
    code: `code-${id}`,
    placedAt,
    statusCode: 'placed',
    vendorNamesAr: ['أبو طارق'],
    vendorNamesEn: ['Abu Tarek'],
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    totalPiasters: 9_000,
    discountPiasters: 0,
    promoCode: '',
    paymentMethod: 'cash',
    itemCount: 1,
    itemPreview: [],
    customer: { name: 'Mona', phone: '+201000000001' },
    addressLine: 'Somewhere',
    location: null,
    rider: null,
    cancelReason: '',
    needsConfirmationCall: false,
  };
}

const layout: BoardLayout = {
  columns: [
    { step: steps[0]!, rows: [order('a', '2026-12-04T17:00:00Z'), order('b', '2026-12-04T18:00:00Z')] },
    { step: steps[1]!, rows: [order('c', '2026-12-04T19:00:00Z')] },
  ],
  unplaced: [order('d', '2026-12-04T16:00:00Z')],
};

test('the stage counts leave out empty stages and put the fullest first', () => {
  const counts = boardCounts(layout);
  assert.deepEqual(counts.map((row) => [row.code, row.count]), [['placed', 2], ['preparing', 1], ['unplaced', 1]]);
});

test('every live order is counted once, leftovers included', () => {
  assert.equal(boardRows(layout).length, 4);
});

test('the longest wait is found across columns and leftovers', () => {
  assert.equal(longestWaiting(layout)?.id, 'd');
  assert.equal(longestWaiting({ columns: [], unplaced: [] }), null);
});

test('each stage gets a plain line from its own tone', () => {
  assert.equal(columnPlainKey(steps[0]!), 'admin.plain.board.column.act');
  assert.equal(columnPlainKey(steps[1]!), 'admin.plain.board.column.moving');
  assert.equal(columnPlainKey(steps[2]!), 'admin.plain.board.column.problem');
});
