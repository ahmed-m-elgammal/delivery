import assert from 'node:assert/strict';
import { test } from 'node:test';
import type { AdminOrderRow, OrderStatusStep } from '../src/features/admin-orders/domain/orders.ts';
import type { BoardLayout } from '../src/features/admin-board/domain/board.ts';
import { arBoardPlain } from '../src/i18n/ar-board-plain.ts';
import { enBoardPlain } from '../src/i18n/en-board-plain.ts';
import {
  boardCounts,
  boardLateCount,
  boardLateLine,
  boardRows,
  columnPlainKey,
  longestWaiting,
  unplacedPlainKey,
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
  assert.equal(columnPlainKey(steps[0]!, 2, false), 'admin.plain.board.column.act');
  assert.equal(columnPlainKey(steps[1]!, 2, false), 'admin.plain.board.column.moving');
  assert.equal(columnPlainKey(steps[2]!, 2, false), 'admin.plain.board.column.problem');
  // a calm column holding a late card reads as work, or the line contradicts the card below it
  assert.equal(columnPlainKey(steps[1]!, 2, true), 'admin.plain.board.column.act');
  // before the stuck read lands the column claims nothing rather than a false alarm
  assert.equal(columnPlainKey(steps[1]!, 2), null);
  // an empty column prints no claim, whatever the late state says
  assert.equal(columnPlainKey(steps[1]!, 0, true), null);
  assert.equal(columnPlainKey(steps[0]!, 0, false), null);
  assert.equal(unplacedPlainKey(1, undefined), null);
  assert.equal(unplacedPlainKey(1, false), 'admin.plain.board.column.other');
  assert.equal(unplacedPlainKey(1, true), 'admin.plain.board.column.act');
  assert.equal(unplacedPlainKey(0, true), null);
});


const plainT =
  (dict: Record<string, string>) =>
  (key: string, vars: Record<string, string | number> = {}): string =>
    (dict[key] ?? key).replace(/\{(\w+)\}/g, (_all, name: string) => String(vars[name] ?? ''));

test('the late count drops out of the sentence at zero and follows the plural family', () => {
  const en = plainT(enBoardPlain);
  const ar = plainT(arBoardPlain);
  const layout: BoardLayout = {
    columns: [
      {
        step: steps[0]!,
        rows: [order('a', '2026-12-04T09:00:00Z'), order('b', '2026-12-04T10:00:00Z')],
      },
    ],
    unplaced: [],
  };
  const late = new Map([['code-a', { overMin: 12 }]]);
  assert.equal(boardLateCount(layout, late), 1);
  assert.equal(boardLateCount(layout, new Map()), 0);
  assert.equal(boardLateLine(en, 'en', 0), null);
  assert.equal(boardLateLine(en, 'en', 1), '1 order is past its limit.');
  assert.equal(boardLateLine(en, 'en', 3), '3 orders are past their limit.');
  assert.equal(boardLateLine(ar, 'ar', 2), 'طلبين فوق الحد.');
});
