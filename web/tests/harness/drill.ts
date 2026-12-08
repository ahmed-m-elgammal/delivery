// Fixtures shared by the two drill-down test files: the order rows, the
// overview built from them, the orders links a screen renders, and the dispatch
// gaps a capped list is drawn from.
import type { AdminOrderRow } from '../../src/features/admin-orders/domain/orders.ts';
import type { OrdersSearch } from '../../src/features/admin-orders/domain/orders-search.ts';
import type { DispatchGaps } from '../../src/features/admin-ops/domain/dispatch.ts';
import type { OverviewOrder } from '../../src/features/admin-overview/domain/overview.ts';
import { pageOf } from '../../src/features/admin-orders/domain/orders.ts';
import { cairoToday } from '../../src/features/orders/domain/history.ts';
import { buildOverview } from '../../src/features/admin-overview/domain/overview.ts';
const { anchors } = await import('./anchors.ts');

// ---------------------------------------------------------------- fixtures

export let serial = 0;
export function order(placedAt: string, statusCode: string, over: Partial<AdminOrderRow> = {}): AdminOrderRow {
  serial += 1;
  return {
    id: `o${serial}`,
    code: `MK-${1000 + serial}`,
    placedAt,
    statusCode,
    cancelReason: '',
    vendorNamesAr: ['أبو طارق'],
    vendorNamesEn: ['Abu Tarek'],
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    totalPiasters: 10_000,
    discountPiasters: 0,
    promoCode: '',
    paymentMethod: 'cash',
    itemCount: 1,
    itemPreview: [],
    customer: { name: 'Customer', phone: '01000000000' },
    addressLine: 'Somewhere',
    location: null,
    rider: null,
    needsConfirmationCall: false,
    ...over,
  } as AdminOrderRow;
}

// Two Cairo days with a boundary order either side of midnight, and one order
// placed late enough UTC that its Cairo day is the next one.
export const ROWS: AdminOrderRow[] = [
  order('2026-12-01T09:00:00+02:00', 'delivered', { totalPiasters: 12_000 }),
  order('2026-12-01T11:00:00+02:00', 'delivered', { totalPiasters: 8_000 }),
  order('2026-12-01T13:00:00+02:00', 'cancelled'),
  order('2026-12-01T15:00:00+02:00', 'on_the_way'),
  order('2026-12-01T17:00:00+02:00', 'placed', { fulfilment: 'pickup', location: null }),
  order('2026-12-01T23:30:00+02:00', 'delivered', { totalPiasters: 5_500 }),
  order('2026-12-01T23:30:00Z', 'placed'), // Cairo 02:30 on 2 Dec
  order('2026-12-02T08:00:00+02:00', 'delivered'),
  order('2026-12-02T09:00:00+02:00', 'refused'),
  order('2026-12-02T10:00:00+02:00', 'placed'),
  order('2026-12-02T11:00:00+02:00', 'delivered'),
  order('2026-12-02T12:00:00+02:00', 'delivered'),
];

export const dayOf = (row: AdminOrderRow) => cairoToday(Date.parse(row.placedAt));

export const OVERVIEW_ORDERS: OverviewOrder[] = ROWS.map((row) => ({
  id: row.id,
  day: dayOf(row),
  status: (row.statusCode === 'refused' ? 'refused' : row.statusCode) as OverviewOrder['status'],
  fulfilment: row.fulfilment,
  deliveryMode: row.deliveryMode,
  itemsPiasters: row.totalPiasters,
  deliveryFeePiasters: 2_500,
}));

export const TODAY = '2026-12-02';
export const COMMISSION = 25;
export const overview = buildOverview(OVERVIEW_ORDERS, TODAY, COMMISSION, 7);
export const overviewState = { status: 'ready', overview, reload: () => {} } as never;

/** Every row the orders list would show for this href, paging like the screen does. */
export function rowsBehind(href: string): AdminOrderRow[] {
  const query = new URLSearchParams(href.slice(href.indexOf('?') + 1));
  const fulfilment = query.get('fulfilment');
  const search: OrdersSearch = {
    from: query.get('from') ?? '',
    to: query.get('to') ?? '',
    fulfilment: fulfilment === 'delivery' || fulfilment === 'pickup' ? fulfilment : null,
    query: query.get('q') ?? '',
  };
  const statusCode = query.get('status');
  const rows: AdminOrderRow[] = [];
  let cursor: string | null = null;
  for (let page = 0; page < 50; page += 1) {
    const answer = pageOf(ROWS, { statusCode, cursor, size: 5, search });
    rows.push(...answer.rows);
    if (answer.nextCursor === null) break;
    cursor = answer.nextCursor;
  }
  return rows;
}

export const ordersLinks = (html: string) => anchors(html).filter((a) => a.href.startsWith('/admin/orders'));

export const dispatchState = (gaps: DispatchGaps) =>
  ({ status: 'ready', gaps, period: '7d', failure: null, stale: false, setPeriod: () => {}, reload: () => {} }) as never;

export function waiting(count: number, total: number | null = count): DispatchGaps {
  return {
    unassignedTotal: total,
    period: '7d',
    fromAt: '2026-11-26T00:00:00+02:00',
    toAt: '2026-12-02T00:00:00+02:00',
    days: 7,
    asOf: new Date().toISOString(),
    held: 0,
    ridersAvailable: null,
    // the chart only draws waits that started, so the measured column is the
    // part of the total whose wait was measured. When the server counted more
    // than the slice holds, the extra ones are the null-since rows that sort
    // last and fall off the end of the slice: a server can send this payload,
    // and the old sum-the-chart arithmetic reads it wrong.
    byHour: [
      { dow: 1, hour: 20, parts: 900, unassigned: Math.min(count, total ?? count), assignMedMin: 4.5 },
    ],
    unassigned: Array.from({ length: count }, (_, index) => ({
      orderCode: ROWS[index % ROWS.length]!.code,
      partId: `p-${index}`,
      status: 'ready',
      vendorAr: 'أبو طارق',
      vendorEn: 'Abu Tarek',
      rider: null,
      ageMin: index + 1,
    })),
  };
}
