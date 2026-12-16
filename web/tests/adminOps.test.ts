import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseHeldTotal } from '../src/features/admin-ops/domain/dispatch.ts';
import {
  opsFailureFor,
  parseOpsTiming,
  parseRefusalCost,
  parseVendorQuality,
  timingIsEmpty,
} from '../src/features/admin-ops/domain/ops.ts';

const ROW = {
  delivered: 46,
  accept_med: 1.8,
  accept_p90: 4.6,
  prep_med: 12.4,
  prep_p90: 21.9,
  ride_med: 17.2,
  ride_p90: 28.4,
  total_med: 34.6,
  total_p90: 52.1,
  late_share: 18.4,
  accept_late_share: 6.2,
  vendor_late_share: 11.7,
  rider_late_share: 9.1,
};

test('timings keep the stages, the shares and the thresholds they used', () => {
  const timing = parseOpsTiming({
    period: '7d',
    from_at: '2026-11-28T00:00:00.000Z',
    to_at: '2026-12-04T14:00:00.000Z',
    days: 7,
    late_accept_min: 5,
    late_delivery_min: 20,
    late_prep_grace_min: 5,
    overall: ROW,
    by_day: [{ ...ROW, day: '2026-12-04' }],
    by_vendor: [{ ...ROW, vendor_id: 'v1', name: { ar: 'أبو طارق', en: 'Abu Tarek' } }],
    by_rider: [{ ...ROW, rider_id: 'r1', name: 'Tarek' }],
  });
  assert.equal(timing.overall?.delivered, 46);
  assert.equal(timing.overall?.totalP90, 52.1);
  assert.equal(timing.overall?.riderLateShare, 9.1);
  assert.equal(timing.lateAcceptMin, 5);
  assert.equal(timing.lateDeliveryMin, 20);
  assert.equal(timing.byDay[0]?.day, '2026-12-04');
  assert.equal(timing.byVendor[0]?.nameEn, 'Abu Tarek');
  assert.equal(timing.byVendor[0]?.nameAr, 'أبو طارق');
  assert.equal(timing.byRider[0]?.name, 'Tarek');
  assert.equal(timingIsEmpty(timing), false);
});

test('a measure the server sends as null stays null, never zero', () => {
  const timing = parseOpsTiming({
    period: 'today',
    overall: { ...ROW, delivered: 0, total_med: null, late_share: null },
    by_day: [],
  });
  assert.equal(timing.overall?.totalMed, null);
  assert.equal(timing.overall?.lateShare, null);
  assert.equal(timingIsEmpty(timing), true);
});

test('vendor quality keeps sold-out lines null until the data exists', () => {
  const quality = parseVendorQuality({
    period: '7d',
    vendor_alert_min: 2,
    held: 1,
    vendors: [
      {
        vendor_id: 'v2',
        name: { ar: 'ماركت السلام' },
        parts: 21,
        rejected: 3,
        reject_rate: 14.3,
        cancelled_by_admin: 1,
        accept_med_min: 3.4,
        accept_p90_min: 7.1,
        over_alert_share: 28.6,
        sold_out_lines: null,
      },
    ],
  });
  const vendor = quality.vendors[0];
  assert.equal(quality.held, 1);
  assert.equal(quality.vendorAlertMin, 2);
  assert.equal(vendor?.rejectRate, 14.3);
  assert.equal(vendor?.soldOutLines, null, 'null means needs data, and must not become 0');
  assert.equal(vendor?.nameEn, 'ماركت السلام', 'a vendor with only Arabic falls back to it');
});

test('refusal cost groups by customer or rider and splits the debts', () => {
  const cost = parseRefusalCost({
    period: '30d',
    group: 'rider',
    total: { count: 3, fee_debt: 7500, food_debt: 12000, paid_to_vendors: 12000 },
    rows: [
      { key: 'r1', name: 'Tarek', count: 2, fee_debt: 4500, food_debt: 12000, oldest_at: '2026-12-01T10:00:00.000Z' },
      { key: 'r2', name: null, count: 1, fee_debt: 3000, food_debt: 0, oldest_at: null },
    ],
  });
  assert.equal(cost.group, 'rider');
  assert.equal(cost.total.feeDebtPiasters, 7500);
  assert.equal(cost.total.paidToVendorsPiasters, 12000);
  assert.equal(cost.rows[0]?.feeDebtPiasters, 4500);
  assert.equal(cost.rows[1]?.name, 'r2', 'a row with no name falls back to its key');
  assert.equal(cost.rows[1]?.oldestAt, null);
  assert.equal(parseRefusalCost({ group: 'customer' }).group, 'customer');
});

test('server failures are worded by the screen, never printed raw', () => {
  assert.equal(opsFailureFor({ code: '42501', message: 'permission denied' }), 'notAllowed');
  assert.equal(opsFailureFor({ code: 'P0001', message: 'admin_kpi:invalid_period' }), 'badPeriod');
  assert.equal(opsFailureFor({ code: 'P0001', message: 'admin_kpi:invalid_group' }), 'badGroup');
  assert.equal(opsFailureFor({ code: 'P0001', message: 'admin_orders:not_admin' }), 'notAllowed');
  assert.equal(opsFailureFor({ code: 'XX000', message: 'boom' }), 'failed');
  assert.equal(opsFailureFor(null), 'failed');
});

test('the held figure reads the total the held list returns, and nothing when it cannot', () => {
  // 0201: the dispatch tile and the list it opens share one read, so the number
  // on the tile is the number of rows behind it
  assert.equal(parseHeldTotal({ rows: [], nextCursor: null, total: 3 }), 3);
  assert.equal(parseHeldTotal({ rows: [], nextCursor: null, total: 0 }), 0);
  // a payload from before 0201, or a read that failed, gives no figure at all -
  // the tile shows a dash rather than a number it cannot stand behind
  assert.equal(parseHeldTotal({ rows: [], nextCursor: null }), null);
  assert.equal(parseHeldTotal({}), null);
  assert.equal(parseHeldTotal(null), null);
});
