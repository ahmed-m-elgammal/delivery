// Wave 1, item 1 and item 2, tested on the screens themselves.
//
// The rule these pin: a number that opens a list must open exactly the rows
// that produced it, and a list the server caps must say so in words. The rows
// are checked through the orders list's own paging function, so "the link is
// exact" means "the list would show that many rows", not "the query string
// looks right".
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { AdminOrderRow } from '../src/features/admin-orders/domain/orders.ts';
import type { OrdersSearch } from '../src/features/admin-orders/domain/orders-search.ts';
import type { DispatchGaps } from '../src/features/admin-ops/domain/dispatch.ts';
import type { OverviewOrder } from '../src/features/admin-overview/domain/overview.ts';
import './harness/register.mjs';

const { markup, anchors } = await import('./harness/anchors.ts');
const { OverviewView } = await import('../src/features/admin-overview/presentation/components/OverviewView.tsx');
const { OrdersListView } = await import('../src/features/admin-orders/presentation/components/OrdersListView.tsx');
const { textOf } = await import('./harness/render.ts');
const { STEPS } = await import('../src/features/admin-orders/data/mock-order-store.ts');
const { DispatchView } = await import('../src/features/admin-ops/presentation/components/DispatchView.tsx');
const { buildOverview, summarizeDay } = await import('../src/features/admin-overview/domain/overview.ts');
const { pageOf } = await import('../src/features/admin-orders/domain/orders.ts');
const { cairoToday } = await import('../src/features/orders/domain/history.ts');

// ---------------------------------------------------------------- fixtures

let serial = 0;
function order(placedAt: string, statusCode: string, over: Partial<AdminOrderRow> = {}): AdminOrderRow {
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
const ROWS: AdminOrderRow[] = [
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

const dayOf = (row: AdminOrderRow) => cairoToday(Date.parse(row.placedAt));

const OVERVIEW_ORDERS: OverviewOrder[] = ROWS.map((row) => ({
  id: row.id,
  day: dayOf(row),
  status: (row.statusCode === 'refused' ? 'refused' : row.statusCode) as OverviewOrder['status'],
  fulfilment: row.fulfilment,
  deliveryMode: row.deliveryMode,
  itemsPiasters: row.totalPiasters,
  deliveryFeePiasters: 2_500,
}));

const TODAY = '2026-12-02';
const COMMISSION = 25;
const overview = buildOverview(OVERVIEW_ORDERS, TODAY, COMMISSION, 7);
const overviewState = { status: 'ready', overview, reload: () => {} } as never;

/** Every row the orders list would show for this href, paging like the screen does. */
function rowsBehind(href: string): AdminOrderRow[] {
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

const ordersLinks = (html: string) => anchors(html).filter((a) => a.href.startsWith('/admin/orders'));

// ------------------------------------------------------- overview drill-downs

test('every day on the overview opens the orders of that Cairo day', () => {
  const html = markup(createElement(OverviewView as never, { state: overviewState }));
  const links = ordersLinks(html);
  for (const day of overview.recentDays) {
    if (day.placed === 0) continue;
    const whole = links.filter((a) => a.params.get('from') === day.day && a.params.get('to') === day.day);
    assert.ok(whole.length > 0, `no link for ${day.day}, which shows ${day.placed} orders placed`);
    assert.ok(
      whole.some((a) => a.params.get('status') === null),
      `${day.day}: the placed figure does not open every status of the day`,
    );
  }
});

test('the delivered figure opens that day\'s delivered orders', () => {
  const html = markup(createElement(OverviewView as never, { state: overviewState }));
  const links = ordersLinks(html);
  for (const day of overview.recentDays) {
    if (day.delivered === 0) continue;
    const delivered = links.filter(
      (a) => a.params.get('from') === day.day && a.params.get('to') === day.day && a.params.get('status') === 'delivered',
    );
    assert.equal(delivered.length, 1, `${day.day}: expected one delivered link, got ${delivered.length}`);
  }
});

test('the two money figures are not links, because no filter can be exact for them', () => {
  const html = markup(createElement(OverviewView as never, { state: overviewState }));
  const links = ordersLinks(html);
  // placed and delivered per row; sales sums items the cards do not print, and
  // income has no delivery-mode filter, so neither may open a list
  assert.equal(links.length, overview.recentDays.length * 2, `${links.length} order links over ${overview.recentDays.length} rows`);
});

test('the links are the same in Arabic', () => {
  const html = markup(createElement(OverviewView as never, { state: overviewState }), 'ar');
  const links = ordersLinks(html);
  assert.ok(links.length >= 3);
  for (const day of overview.recentDays) {
    if (day.placed === 0) continue;
    assert.ok(
      links.some((a) => a.params.get('from') === day.day && a.params.get('to') === day.day && a.params.get('status') === null),
      `ar: no placed link for ${day.day}`,
    );
  }
});

test('the rows behind a placed link are exactly the orders counted, day after day', () => {
  const html = markup(createElement(OverviewView as never, { state: overviewState }));
  const links = ordersLinks(html);
  for (const day of overview.recentDays) {
    if (day.placed === 0) continue;
    const link = links.find(
      (a) => a.params.get('from') === day.day && a.params.get('to') === day.day && a.params.get('status') === null,
    );
    assert.ok(link, `no placed link for ${day.day}`);
    const rows = rowsBehind(link.href);
    assert.equal(rows.length, day.placed, `${day.day}: link opens ${rows.length} rows, the figure says ${day.placed}`);
    for (const row of rows) assert.equal(dayOf(row), day.day, `${row.code} is on another Cairo day`);
  }
});

test('the rows behind a delivered link are exactly the delivered orders counted', () => {
  const html = markup(createElement(OverviewView as never, { state: overviewState }));
  const links = ordersLinks(html);
  for (const day of overview.recentDays) {
    if (day.delivered === 0) continue;
    const link = links.find(
      (a) => a.params.get('from') === day.day && a.params.get('to') === day.day && a.params.get('status') === 'delivered',
    );
    assert.ok(link, `no delivered link for ${day.day}`);
    const rows = rowsBehind(link.href);
    assert.equal(rows.length, day.delivered, `${day.day}: link opens ${rows.length} rows, the figure says ${day.delivered}`);
    for (const row of rows) assert.equal(row.statusCode, 'delivered');
    // the same rows the overview summed the food total from
    const summed = summarizeDay(OVERVIEW_ORDERS, day.day, COMMISSION).salesPiasters;
    assert.equal(
      rows.reduce((total, row) => total + row.totalPiasters, 0),
      summed,
      `${day.day}: the delivered rows do not add up to the sales figure`,
    );
  }
});

// ------------------------------------------------------- dispatch order links

const dispatchState = (gaps: DispatchGaps) =>
  ({ status: 'ready', gaps, period: '7d', failure: null, stale: false, setPeriod: () => {}, reload: () => {} }) as never;

function waiting(count: number, total: number | null = count): DispatchGaps {
  return {
    unassignedTotal: total,
    period: '7d',
    fromAt: '2026-11-26T00:00:00+02:00',
    toAt: '2026-12-02T00:00:00+02:00',
    days: 7,
    asOf: new Date().toISOString(),
    held: 0,
    ridersAvailable: null,
    byHour: [{ dow: 1, hour: 20, parts: 900, unassigned: 500, assignMedMin: 4.5 }],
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

test('an order number on dispatch opens that order in the orders list', () => {
  const gaps = waiting(3);
  const html = markup(createElement(DispatchView as never, { state: dispatchState(gaps) }));
  const links = ordersLinks(html);
  for (const row of gaps.unassigned) {
    const link = links.find((a) => a.params.get('q') === row.orderCode);
    assert.ok(link, `${row.orderCode} is not a link`);
    const rows = rowsBehind(link.href);
    assert.ok(rows.some((candidate) => candidate.code === row.orderCode), `${row.orderCode} link opens no such order`);
  }
});

test('an order code that two orders share opens both, until the code is unique', () => {
  // Documented, not approved: today's codes are MK- plus six hex characters
  // and two orders can share one, so a code link is not exact. The order_no
  // migration is what makes it exact; this test is here so the day it lands
  // the old behaviour is visible rather than assumed away.
  const twin = order('2026-12-02T13:00:00+02:00', 'placed', { code: ROWS[0]!.code });
  const rows = [...ROWS, twin];
  const query = new URLSearchParams(`q=${encodeURIComponent(ROWS[0]!.code)}`);
  const answer = pageOf(rows, {
    statusCode: null,
    cursor: null,
    size: 50,
    search: { from: '', to: '', fulfilment: null, query: query.get('q') ?? '' },
  });
  assert.equal(answer.rows.length, 2, 'a shared code no longer opens two orders; check whether the migration landed');
});

test('a dispatch list the server capped says so, in both languages, and the tile stays a total', () => {
  const gaps = waiting(200, 340);
  const en = markup(createElement(DispatchView as never, { state: dispatchState(gaps) }));
  assert.match(en, /200 of 340/i, 'English list does not say how many of how many it shows');
  assert.match(en, /500/, 'the tile no longer reads the window total');

  const ar = markup(createElement(DispatchView as never, { state: dispatchState(gaps) }), 'ar');
  assert.match(ar, /200 من 340/, 'Arabic list does not say how many of how many it shows');
});

test('a dispatch window with exactly 200 waiting parts does not claim there is more', () => {
  // the server sent all 200 it counted, so there is nothing to warn about
  const html = markup(createElement(DispatchView as never, { state: dispatchState(waiting(200, 200)) }));
  assert.doesNotMatch(html, /more than 200|and there are more|200 or more/i);
  assert.doesNotMatch(html, /oldest 200|200 of/i, 'a complete list still claims it was cut');
});

test('a server that does not say how many are waiting still says the list was cut', () => {
  // An older answer carries no total. The screen must fall back to naming what
  // it shows, and must not read as a complete list.
  const html = markup(createElement(DispatchView as never, { state: dispatchState(waiting(200, null)) }));
  assert.match(html, /shows the oldest 200/i, 'no total and no warning: the list reads as complete');
  assert.doesNotMatch(html, /200 of/i);
});

test('a day link lands on a list that says how many of how many it is showing', () => {
  // The destination has to answer "is this all of them": a page of 5 rows with
  // no count reads as a complete list.
  const html = markup(
    createElement(OrdersListView as never, {
      state: {
        status: 'ready',
        steps: STEPS,
        statusCode: null,
        search: { from: '2026-12-01', to: '2026-12-01', fulfilment: null, query: '' },
        reversed: false,
        searching: true,
        setSearch: () => {},
        clearSearch: () => {},
        rows: ROWS.slice(0, 5),
        total: 42,
        lateByCode: new Map(),
        stale: false,
        moreFailed: false,
        hasMore: true,
        loadingMore: false,
        selectStatus: () => {},
        loadMore: () => {},
        reload: () => {},
        actions: {},
      },
    }),
  );
  const text = textOf(html);
  assert.match(text, /\b5 of 42\b/, `the list does not say how many of how many: ${text.slice(0, 200)}`);
});

/** The orders list state, with only the count varying. */
function ordersListState(total: number | null) {
  return {
    status: 'ready',
    steps: STEPS,
    statusCode: null,
    search: { from: '2026-12-01', to: '2026-12-01', fulfilment: null, query: '' },
    reversed: false,
    searching: true,
    setSearch: () => {},
    clearSearch: () => {},
    rows: ROWS.slice(0, 5),
    total,
    lateByCode: new Map(),
    stale: false,
    moreFailed: false,
    hasMore: true,
    loadingMore: false,
    selectStatus: () => {},
    loadMore: () => {},
    reload: () => {},
    actions: {},
  };
}

test('the orders list stays quiet when the count is the rows it already shows', () => {
  // five of five says nothing new, and a cap line there reads as a warning.
  const html = markup(createElement(OrdersListView as never, { state: ordersListState(5) }));
  assert.doesNotMatch(textOf(html), /\bof\s+5\b/, 'a count equal to the rows shown still prints a cap line');
});

test('the orders list does not invent a count when the server sent none', () => {
  // the unfiltered read (admin_orders_page) carries no total, so the field is null.
  const html = markup(createElement(OrdersListView as never, { state: ordersListState(null) }));
  assert.doesNotMatch(textOf(html), /\bof\s+\d+/i, 'a missing count turned into a made-up total');
});

test('the orders list prints the dropped-filter note when the hook reports one', () => {
  const base = {
    status: 'ready',
    steps: STEPS,
    statusCode: null,
    search: { from: '', to: '', fulfilment: null, query: '' },
    reversed: false,
    searching: false,
    setSearch: () => {},
    clearSearch: () => {},
    rows: ROWS.slice(0, 2),
    lateByCode: new Map(),
    stale: false,
    moreFailed: false,
    hasMore: false,
    loadingMore: false,
    selectStatus: () => {},
    loadMore: () => {},
    reload: () => {},
    actions: {},
  };
  const withNote = textOf(markup(createElement(OrdersListView as never, { state: { ...base, droppedStatus: true } })));
  assert.match(withNote, /dropped/i, 'the dropped-filter note is not on the screen');
  const without = textOf(markup(createElement(OrdersListView as never, { state: { ...base, droppedStatus: false } })));
  assert.doesNotMatch(without, /dropped/i, 'the note shows when nothing was dropped');

  const ar = textOf(
    markup(createElement(OrdersListView as never, { state: { ...base, droppedStatus: true } }), 'ar'),
  );
  assert.match(ar, /اتشال|مسقط|مش موجود/, `the Arabic note is missing: ${ar.slice(0, 160)}`);
});

test('a dispatch list under the cap says nothing about a cap', () => {
  const html = markup(createElement(DispatchView as never, { state: dispatchState(waiting(199)) }));
  assert.doesNotMatch(html, /shows the oldest/i);
});
