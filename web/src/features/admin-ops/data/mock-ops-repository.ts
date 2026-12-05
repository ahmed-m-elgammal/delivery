// Demo figures for a build with no Supabase. The shapes match 0069 exactly.
import type { DispatchGaps, StuckOrders } from '../domain/dispatch.ts';
import type {
  KpiPeriod,
  OpsTiming,
  RefusalCost,
  RefusalGroup,
  TimingRow,
  VendorQuality,
} from '../domain/ops.ts';
import type { OpsRepository } from './ops-repository.ts';
import { demoReadFailed } from '../../../lib/demo-fail.ts';

const ROW: TimingRow = {
  delivered: 46,
  acceptMed: 1.8,
  acceptP90: 4.6,
  prepMed: 12.4,
  prepP90: 21.9,
  rideMed: 17.2,
  rideP90: 28.4,
  totalMed: 34.6,
  totalP90: 52.1,
  lateShare: 18.4,
  acceptLateShare: 6.2,
  vendorLateShare: 11.7,
  riderLateShare: 9.1,
};

const TODAY = new Date().toISOString().slice(0, 10);

function timing(period: KpiPeriod): OpsTiming {
  const days = period === 'today' ? 1 : period === '7d' ? 7 : 30;
  return {
    period,
    fromAt: new Date(Date.now() - days * 86_400_000).toISOString(),
    toAt: new Date().toISOString(),
    days,
    lateAcceptMin: 5,
    lateDeliveryMin: 20,
    latePrepGraceMin: 5,
    overall: { ...ROW, delivered: 46 * days },
    byDay: [
      { ...ROW, day: TODAY },
      { ...ROW, day: new Date(Date.now() - 86_400_000).toISOString().slice(0, 10), delivered: 39, totalMed: 36.2 },
      { ...ROW, day: new Date(Date.now() - 2 * 86_400_000).toISOString().slice(0, 10), delivered: 51, totalMed: 32.8 },
    ],
    byVendor: [
      { ...ROW, id: 'v1', name: 'Abu Tarek', nameAr: 'أبو طارق', nameEn: 'Abu Tarek', delivered: 28 },
      { ...ROW, id: 'v2', name: 'El Salam Market', nameAr: 'ماركت السلام', nameEn: 'El Salam Market', delivered: 11, prepMed: 8.2 },
    ],
    byRider: [
      { ...ROW, id: 'r1', name: 'Tarek', nameAr: 'Tarek', nameEn: 'Tarek', delivered: 19 },
      { ...ROW, id: 'r2', name: 'Hany', nameAr: 'Hany', nameEn: 'Hany', delivered: 15, rideMed: 19.8 },
    ],
  };
}

const QUALITY: VendorQuality = {
  period: '7d',
  vendorAlertMin: 2,
  held: 1,
  vendors: [
    { vendorId: 'v1', nameAr: 'أبو طارق', nameEn: 'Abu Tarek', parts: 34, rejected: 1, rejectRate: 2.9, cancelledByAdmin: 0, acceptMedMin: 1.6, acceptP90Min: 4.2, overAlertShare: 8.8, soldOutLines: null },
    { vendorId: 'v2', nameAr: 'ماركت السلام', nameEn: 'El Salam Market', parts: 21, rejected: 3, rejectRate: 14.3, cancelledByAdmin: 1, acceptMedMin: 3.4, acceptP90Min: 7.1, overAlertShare: 28.6, soldOutLines: null },
  ],
};

function refusalCost(period: KpiPeriod, group: RefusalGroup): RefusalCost {
  const rows = group === 'customer'
    ? [
        { key: 'c1', name: 'Mona', count: 2, feeDebtPiasters: 4_500, foodDebtPiasters: 12_000, oldestAt: new Date(Date.now() - 96 * 3_600_000).toISOString() },
        { key: 'c2', name: 'Hassan', count: 1, feeDebtPiasters: 3_000, foodDebtPiasters: 0, oldestAt: new Date(Date.now() - 20 * 3_600_000).toISOString() },
      ]
    : [
        { key: 'r1', name: 'Tarek', count: 2, feeDebtPiasters: 4_500, foodDebtPiasters: 12_000, oldestAt: new Date(Date.now() - 96 * 3_600_000).toISOString() },
        { key: 'r2', name: 'Hany', count: 1, feeDebtPiasters: 3_000, foodDebtPiasters: 0, oldestAt: new Date(Date.now() - 20 * 3_600_000).toISOString() },
      ];
  return {
    period,
    group,
    total: { count: 3, feeDebtPiasters: 7_500, foodDebtPiasters: 12_000, paidToVendorsPiasters: 12_000 },
    rows,
  };
}

const NOW = new Date().toISOString();

function dispatchGaps(period: KpiPeriod): DispatchGaps {
  const days = period === 'today' ? 1 : period === '7d' ? 7 : 30;
  return {
    period,
    fromAt: new Date(Date.now() - days * 86_400_000).toISOString(),
    toAt: NOW,
    days,
    asOf: NOW,
    held: 1,
    ridersAvailable: null,
    byHour: [
      // unassigned adds up to the two rows in the waiting list below: the chart
      // series and the list are one population, the parts waiting for a rider now
      { dow: 4, hour: 13, parts: 14, unassigned: 0, assignMedMin: 2.4 },
      { dow: 4, hour: 20, parts: 22, unassigned: 1, assignMedMin: 6.8 },
      { dow: 5, hour: 14, parts: 18, unassigned: 0, assignMedMin: 3.1 },
      { dow: 5, hour: 21, parts: 26, unassigned: 1, assignMedMin: 9.2 },
    ],
    unassigned: [
      { orderCode: 'MK-1188', partId: 'p-3f2a', status: 'ready', vendorAr: 'أبو طارق', vendorEn: 'Abu Tarek', rider: null, ageMin: 12.4 },
      { orderCode: 'MK-1191', partId: 'p-77b1', status: 'ready', vendorAr: 'ماركت السلام', vendorEn: 'El Salam Market', rider: null, ageMin: 3.8 },
      // went ready with no ready event: it needs a rider, and nobody can say how long
      { orderCode: 'MK-6522', partId: 'p-0c4d', status: 'ready', vendorAr: 'أبو طارق', vendorEn: 'Abu Tarek', rider: null, ageMin: null },
    ],
  };
}

const STUCK: StuckOrders = {
  asOf: NOW,
  rows: [
    { orderCode: 'MK-1180', partId: 'p-51aa', status: 'ready', ageMin: 47.2, stuckOverMin: 32.2, waitingOn: 'rider', vendorAr: 'أبو طارق', vendorEn: 'Abu Tarek', rider: null, alertFiredAt: null },
    // the demo order MK-1067 (preparing, no rider) so the stuck screen and the
    // orders list show the same order as late, which is what the two now agree on
    { orderCode: 'MK-1067', partId: 'p-9c11', status: 'preparing', ageMin: 22, stuckOverMin: 12.4, waitingOn: 'vendor', vendorAr: 'ماركت السلام', vendorEn: 'El Salam Market', rider: null, alertFiredAt: new Date(Date.now() - 6 * 60_000).toISOString() },
    // a second late part of the same order: one stuck order with two problems, so
    // the headline counts it once and the table below shows both
    { orderCode: 'MK-1067', partId: 'p-9c12', status: 'preparing', ageMin: 21, stuckOverMin: 8.1, waitingOn: 'rider', vendorAr: 'أبو طارق', vendorEn: 'Abu Tarek', rider: null, alertFiredAt: null },
    { orderCode: 'MK-1177', partId: 'p-2d4f', status: 'on_the_way', ageMin: 63.1, stuckOverMin: 21.1, waitingOn: 'rider', vendorAr: 'أبو طارق', vendorEn: 'Abu Tarek', rider: 'Tarek', alertFiredAt: null },
  ],
};

// `?demoRows=0|1|2|3` trims these fixtures to that many rows, so the count
// sentences can be read at every plural branch in a real screen instead of only
// in a test. Demo only, the same shape as `?demoFail`: it exists in a build with
// no backend, and every other build reads the fixtures whole.
function demoRows(fallback: number): number {
  if (typeof window === 'undefined') return fallback;
  const asked = new URLSearchParams(window.location.search).get('demoRows');
  if (asked === null) return fallback;
  const limit = Number(asked);
  return Number.isFinite(limit) && limit >= 0 ? Math.min(limit, fallback) : fallback;
}

// `?demoFill=N` repeats the fixtures up to N rows, so the `many` branch (eleven
// and up) can be read on a real screen. Demo only, the same shape as
// `?demoRows`: it exists in a build with no backend.
function demoFill(): number {
  if (typeof window === 'undefined') return 0;
  const asked = new URLSearchParams(window.location.search).get('demoFill');
  if (asked === null) return 0;
  const target = Number(asked);
  return Number.isFinite(target) && target > 0 ? Math.min(target, 60) : 0;
}

/** `rows` repeated to `target`, each round's copies given their own code. */
function repeat<T extends { orderCode: string; partId: string }>(rows: T[], target: number): T[] {
  const out: T[] = [];
  // nothing to repeat: the screen shows its own empty state rather than a throw
  if (rows.length === 0) return out;
  for (let index = 0; out.length < target; index += 1) {
    const row = rows[index % rows.length];
    const round = Math.floor(index / rows.length);
    out.push(round === 0 ? row : { ...row, orderCode: `${row.orderCode}-${round}`, partId: `${row.partId}-${round}` });
  }
  return out;
}

/** The first rows that cover `limit` distinct orders, both parts of one order kept. */
function firstOrders(rows: StuckOrders['rows'], limit: number): StuckOrders['rows'] {
  const seen = new Set<string>();
  const kept: StuckOrders['rows'] = [];
  for (const row of rows) {
    if (!seen.has(row.orderCode)) {
      if (seen.size === limit) break;
      seen.add(row.orderCode);
    }
    kept.push(row);
  }
  return kept;
}

/** The refusal figures trimmed to `limit` refused orders, so the lead and the rows agree. */
function firstRefusals(cost: RefusalCost, limit: number): RefusalCost {
  let remaining = limit;
  const rows: RefusalCost['rows'] = [];
  for (const row of cost.rows) {
    if (remaining <= 0) break;
    const take = Math.min(row.count, remaining);
    rows.push({ ...row, count: take });
    remaining -= take;
  }
  return { ...cost, total: { ...cost.total, count: limit }, rows };
}

export const adminOpsRepository: OpsRepository = {
  timing: (period) =>
    demoReadFailed('ops.timing') ? Promise.reject(new Error('demo read failed')) : Promise.resolve(timing(period)),
  vendorQuality: (period) => Promise.resolve({ ...QUALITY, period }),
  refusalCost: (period, group) => {
    const cost = refusalCost(period, group);
    const trimmed = firstRefusals(cost, demoRows(cost.total.count));
    const fill = demoFill();
    // demoRows=0 and a fill together leave nothing to repeat, and the screen has
    // its own empty state for that; filling an empty list would throw
    if (fill <= trimmed.rows.length || trimmed.rows.length === 0) return Promise.resolve(trimmed);
    const rows = Array.from({ length: fill }, (_, index) => ({
      ...trimmed.rows[index % trimmed.rows.length],
      key: `${trimmed.rows[index % trimmed.rows.length].key}-${Math.floor(index / trimmed.rows.length)}`,
    }));
    return Promise.resolve({ ...trimmed, total: { ...trimmed.total, count: fill }, rows });
  },
  dispatchGaps: (period) => {
    const gaps = dispatchGaps(period);
    const trimmed = gaps.unassigned.slice(0, demoRows(gaps.unassigned.length));
    const fill = demoFill();
    if (fill <= trimmed.length) return Promise.resolve({ ...gaps, unassigned: trimmed });
    // the waiting count is the rows with a measured wait, so those are what get
    // repeated; the rows with no ready event stay single, which is what they are
    const aged = trimmed.filter((row) => row.ageMin !== null);
    const unmeasured = trimmed.filter((row) => row.ageMin === null);
    // the same combination on this branch: no measured rows to repeat
    if (aged.length === 0) return Promise.resolve({ ...gaps, unassigned: trimmed });
    return Promise.resolve({ ...gaps, unassigned: [...repeat(aged, fill), ...unmeasured] });
  },
  stuckOrders: () => {
    const rows = firstOrders(STUCK.rows, demoRows(4));
    const fill = demoFill();
    // the stuck headline counts distinct orders, so a filled row needs its own
    // code or the count stays at the four orders the fixture names
    // demoRows=0 with a fill: there is no row to copy, and the screen has its own
    // empty state, so the list stays empty rather than throwing
    const filled = fill > rows.length && rows.length > 0
      ? Array.from({ length: fill }, (_, index) => ({
          ...rows[index % rows.length],
          orderCode: `${rows[index % rows.length].orderCode}-${index}`,
          partId: `${rows[index % rows.length].partId}-${index}`,
        }))
      : rows;
    return Promise.resolve({ ...STUCK, rows: filled });
  },
};
