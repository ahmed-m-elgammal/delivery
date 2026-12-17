import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  cairoToday,
  cashAtBranch,
  historyState,
  parseHistory,
  shiftDay,
  type RawHistory,
} from '../src/features/orders/domain/history.ts';

const raw: RawHistory = {
  day: '2026-12-04',
  orders: [
    {
      part_id: 'p1',
      number: 'MK-1A2B3C',
      status: 'collected',
      fulfilment: 'pickup',
      delivery_mode: null,
      total_piasters: '4000',
      placed_at: '2026-12-04T09:00:00Z',
      closed_at: '2026-12-04T09:40:00Z',
      item_count: 1,
      customer_name: 'Mona Adel',
      note: ' Ring twice ',
      cash_holder: 'vendor',
    },
    {
      part_id: 'p2',
      number: 'MK-4D5E6F',
      status: 'delivered',
      fulfilment: 'delivery',
      delivery_mode: 'platform_riders',
      total_piasters: '2000',
      placed_at: '2026-12-04T10:00:00Z',
      closed_at: null,
      item_count: 2,
      customer_name: null,
      cash_holder: 'rider',
    },
    {
      part_id: 'p3',
      number: 'MK-7A8B9C',
      status: 'rejected',
      fulfilment: 'delivery',
      delivery_mode: 'platform_riders',
      total_piasters: '1500',
      placed_at: '2026-12-04T11:00:00Z',
      closed_at: '2026-12-04T11:02:00Z',
      item_count: 1,
      customer_name: 'Karim',
      cash_holder: 'rider',
    },
  ],
  totals: {
    orders: 3,
    sold_piasters: 6000,
    open_piasters: 0,
    collected_piasters: 6000,
    pickup_piasters: 4000,
    own_rider_piasters: 0,
    platform_piasters: 2000,
    lost_piasters: 1500,
    cancelled: 0,
    rejected: 1,
  },
  server_time: '2026-12-04T12:00:00Z',
};

test('a day maps to rows and to its reconcile', () => {
  const day = parseHistory(raw);
  assert.equal(day.day, '2026-12-04');
  assert.equal(day.rows.length, 3);
  assert.equal(day.totals.soldPiasters, 6000);
  assert.equal(day.totals.rejected, 1);
});

test('a row keeps the customer note, and a row without one reads null (0233)', () => {
  const day = parseHistory(raw);
  assert.equal(day.rows[0]?.note, 'Ring twice');
  assert.equal(day.rows[1]?.note, null);
  assert.equal(day.rows[2]?.note, null);
});

test('a row knows whether it is finished, lost or still open', () => {
  assert.equal(historyState('collected'), 'done');
  assert.equal(historyState('delivered'), 'done');
  assert.equal(historyState('rejected'), 'lost');
  assert.equal(historyState('cancelled'), 'lost');
  assert.equal(historyState('ready_for_pickup'), 'ready');
  assert.equal(historyState('on_the_way'), 'out');
  const day = parseHistory(raw);
  assert.deepEqual(day.rows.map((row) => row.state), ['done', 'done', 'lost']);
});

test('the cash the branch itself took is pickup plus its own riders', () => {
  const day = parseHistory(raw);
  assert.equal(cashAtBranch(day.totals), 4000);
  assert.equal(cashAtBranch({ ...day.totals, ownRiderPiasters: 3000 }), 7000);
  // a platform rider's cash is never the branch's
  assert.equal(day.rows[1].cashHolder, 'rider');
  assert.equal(day.rows[0].cashHolder, 'vendor');
});

test('a missing list and zero totals still parse', () => {
  const empty = parseHistory({ ...raw, orders: null });
  assert.equal(empty.rows.length, 0);
});

test('days move by whole days across a month and a year', () => {
  assert.equal(shiftDay('2026-12-04', -1), '2026-12-03');
  assert.equal(shiftDay('2026-12-31', 1), '2027-01-01');
  assert.equal(shiftDay('2026-03-01', -1), '2026-02-28');
});

test('today is the Cairo day, not the device day', () => {
  // 22:30 UTC on 4 Dec is already 00:30 on 5 Dec in Cairo (UTC+2)
  assert.equal(cairoToday(Date.parse('2026-12-04T22:30:00Z')), '2026-12-05');
  assert.equal(cairoToday(Date.parse('2026-12-04T08:00:00Z')), '2026-12-04');
});
