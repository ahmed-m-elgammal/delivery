import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseDispatchGaps, parseStuckOrders, ridersNoteKey, ridersSupply, weekOrder } from '../src/features/admin-ops/domain/dispatch.ts';
import { splitWaiting, waitingParts } from '../src/features/admin-ops/domain/ops-insight.ts';
import { stepLabelKey } from '../src/lib/step-label.ts';
import { adminOpsRepository } from '../src/features/admin-ops/data/mock-ops-repository.ts';
import { hourlySeries } from '../src/features/admin-ops/domain/ops-insight.ts';

const GAPS = {
  period: '7d',
  from_at: '2026-11-28T00:00:00.000Z',
  to_at: '2026-12-04T14:00:00.000Z',
  days: 7,
  as_of: '2026-12-04T14:00:00.000Z',
  held: 1,
  riders_available: null,
  by_hour: [
    { dow: 4, hour: 20, parts: 22, unassigned: 4, assign_med_min: 6.8 },
    { dow: 4, hour: 13, parts: 14, unassigned: 1, assign_med_min: 2.4 },
    { dow: 5, hour: 14, parts: 18, unassigned: 2, assign_med_min: null },
  ],
  unassigned: [
    {
      order_code: 'MK-1188',
      part_id: 'p-3f2a',
      status: 'ready',
      vendor: { ar: 'أبو طارق', en: 'Abu Tarek' },
      rider: null,
      age_min: 12.4,
    },
  ],
};

test('dispatch keeps the demand rows and reads missing rider supply as unknown, not zero', () => {
  const gaps = parseDispatchGaps(GAPS);
  assert.equal(gaps.ridersAvailable, null);
  assert.equal(gaps.held, 1);
  assert.equal(gaps.byHour.length, 3);
  assert.equal(gaps.byHour[0]?.assignMedMin, 6.8);
  assert.equal(gaps.unassigned[0]?.orderCode, 'MK-1188');
  assert.equal(gaps.unassigned[0]?.vendorEn, 'Abu Tarek');
  assert.equal(gaps.unassigned[0]?.rider, null);
});

test('a vendor name given as a plain string still fills both languages', () => {
  const gaps = parseDispatchGaps({
    ...GAPS,
    unassigned: [{ ...GAPS.unassigned[0], vendor: 'Abu Tarek' }],
  });
  assert.equal(gaps.unassigned[0]?.vendorAr, 'Abu Tarek');
  assert.equal(gaps.unassigned[0]?.vendorEn, 'Abu Tarek');
});

test('the week reads Sunday first, then by hour', () => {
  const rows = weekOrder(parseDispatchGaps(GAPS).byHour);
  assert.deepEqual(
    rows.map((row) => `${row.dow}-${row.hour}`),
    ['4-13', '4-20', '5-14'],
  );
});

test('stuck rows keep how far over the limit and who they wait on', () => {
  const stuck = parseStuckOrders({
    as_of: '2026-12-04T14:00:00.000Z',
    rows: [
      {
        order_code: 'MK-1180',
        part_id: 'p-51aa',
        status: 'ready',
        age_min: 47.2,
        stuck_over_min: 32.2,
        waiting_on: 'rider',
        vendor: { ar: 'أبو طارق', en: 'Abu Tarek' },
        rider: null,
        alert_fired_at: null,
      },
      {
        order_code: 'MK-1183',
        part_id: 'p-9c11',
        status: 'placed',
        age_min: 9.6,
        stuck_over_min: 7.6,
        waiting_on: 'vendor',
        vendor: { ar: 'ماركت السلام', en: 'El Salam Market' },
        rider: null,
        alert_fired_at: '2026-12-04T13:54:00.000Z',
      },
    ],
  });
  assert.equal(stuck.rows.length, 2);
  assert.equal(stuck.rows[0]?.waitingOn, 'rider');
  assert.equal(stuck.rows[0]?.stuckOverMin, 32.2);
  assert.equal(stuck.rows[0]?.alertFiredAt, null);
  assert.equal(stuck.rows[1]?.waitingOn, 'vendor');
  assert.equal(stuck.rows[1]?.alertFiredAt, '2026-12-04T13:54:00.000Z');
});

test('an unknown waiting-on value falls back to the vendor step', () => {
  const stuck = parseStuckOrders({ as_of: '', rows: [{ part_id: 'p', waiting_on: 'ops' }] });
  assert.equal(stuck.rows[0]?.waitingOn, 'vendor');
  assert.equal(stuck.rows[0]?.rider, null);
});

test('a status code reads the step label the order screens already use', () => {
  assert.equal(stepLabelKey('placed'), 'admin.orders.step.placed');
  assert.equal(stepLabelKey('on_the_way'), 'admin.orders.step.onTheWay');
  assert.equal(stepLabelKey('ready_for_pickup'), 'admin.orders.step.readyForPickup');
});

test('riders online is a dash with its reason, and a real zero is still a number', () => {
  const unknown = parseDispatchGaps(GAPS);
  assert.deepEqual(ridersSupply(unknown), { known: false });
  assert.equal(ridersNoteKey(unknown), 'admin.dispatch.ridersWhy');
  const known = parseDispatchGaps({ ...GAPS, riders_available: 4 });
  assert.deepEqual(ridersSupply(known), { known: true, value: 4 });
  assert.equal(ridersNoteKey(known), null);
  // no riders online is a fact, not missing data: it keeps its zero and loses the note
  const none = parseDispatchGaps({ ...GAPS, riders_available: 0 });
  assert.deepEqual(ridersSupply(none), { known: true, value: 0 });
  assert.equal(ridersNoteKey(none), null);
});

test('the demo cannot show a lead and a list that count different parts', async () => {
  const gaps = await adminOpsRepository.dispatchGaps('7d');
  // The chart's waiting series and the list under it are one population, minus
  // the parts whose wait nobody measured (0095): a part that never went ready is
  // in the list with no figure and is not a bucket in the chart.
  assert.equal(
    gaps.byHour.reduce((sum, row) => sum + row.unassigned, 0),
    gaps.unassigned.filter((row) => row.ageMin !== null).length,
    'by_hour.unassigned adds up to the rows in the waiting list whose wait is known',
  );
  assert.ok(
    gaps.unassigned.some((row) => row.ageMin === null),
    'the demo shows a part whose wait is unknown, or the unknown state is unreachable on screen',
  );
  // the number the tile and the lead show is the number of rows in the list,
  // unmeasured parts included: "2 waiting" over three rows is the defect
  assert.equal(
    waitingParts(gaps.byHour, gaps.unassigned),
    gaps.unassigned.length,
    'the waiting number counts every part in the waiting list, measured or not',
  );
  // 0087 lists only packed parts: a placed part is not waiting for a rider
  assert.deepEqual(
    [...new Set(gaps.unassigned.map((row) => row.status))],
    ['ready'],
    'every part in the waiting list is packed',
  );
});

test('the chart draws every part the tile counts', () => {
  const gaps = parseDispatchGaps(GAPS);
  const tile = gaps.byHour.reduce((sum, row) => sum + row.parts, 0);
  const drawn = hourlySeries(gaps.byHour).reduce((sum, row) => sum + row.parts, 0);
  assert.equal(drawn, tile, 'the hourly series adds up to the parts tile');
  const waitingTile = gaps.byHour.reduce((sum, row) => sum + row.unassigned, 0);
  const waitingDrawn = hourlySeries(gaps.byHour).reduce((sum, row) => sum + row.unassigned, 0);
  assert.equal(waitingDrawn, waitingTile, 'the waiting series adds up to the waiting tile');
});

test('a waiting part with no measured wait is counted in words, not drawn as a bar', () => {
  const rows = [
    { orderCode: 'MK-1', partId: 'p1', status: 'ready' as const, vendorEn: 'a', vendorAr: 'أ', rider: null, ageMin: 41 },
    { orderCode: 'MK-2', partId: 'p2', status: 'ready' as const, vendorEn: 'b', vendorAr: 'ب', rider: null, ageMin: 12 },
    { orderCode: 'MK-3', partId: 'p3', status: 'ready' as const, vendorEn: 'c', vendorAr: 'ج', rider: null, ageMin: null },
  ];
  const split = splitWaiting(rows);
  // the bar list and the lead read the same two rows, so they cannot disagree
  assert.equal(split.known.length, 2);
  assert.deepEqual(split.known.map((row) => row.orderCode), ['MK-1', 'MK-2']);
  // the third row is still a part someone has to assign, so it is said out loud
  assert.equal(split.unmeasured, 1);

  const noneKnown = splitWaiting(rows.filter((row) => row.ageMin === null));
  assert.equal(noneKnown.known.length, 0);
  assert.equal(noneKnown.unmeasured, 1);
  assert.equal(noneKnown.total, 1);
});

test('the waiting number is the parts waiting, not the waits we measured', () => {
  const rows = [
    { orderCode: 'MK-1', partId: 'p1', status: 'ready' as const, vendorEn: 'a', vendorAr: 'أ', rider: null, ageMin: 41 },
    { orderCode: 'MK-2', partId: 'p2', status: 'ready' as const, vendorEn: 'b', vendorAr: 'ب', rider: null, ageMin: 12 },
    { orderCode: 'MK-3', partId: 'p3', status: 'ready' as const, vendorEn: 'c', vendorAr: 'ج', rider: null, ageMin: null },
  ];
  // by_hour holds only the two it can bucket (0095 drops the part that never
  // went ready), so a number read off the chart alone would say two
  const byHour = [{ unassigned: 2 }];
  assert.equal(waitingParts(byHour, rows), 3, 'three parts are waiting for a rider');
  assert.equal(waitingParts(byHour, rows), splitWaiting(rows).total);
  // and it does not invent a part when every wait was measured
  assert.equal(waitingParts(byHour, rows.filter((row) => row.ageMin !== null)), 2);
});
