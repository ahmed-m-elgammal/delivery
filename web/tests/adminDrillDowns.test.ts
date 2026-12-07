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
import './harness/register.mjs';
const { markup, anchors } = await import('./harness/anchors.ts');
const { OverviewView } = await import('../src/features/admin-overview/presentation/components/OverviewView.tsx');
const { OrdersListView } = await import('../src/features/admin-orders/presentation/components/OrdersListView.tsx');
const { textOf } = await import('./harness/render.ts');
const { STEPS } = await import('../src/features/admin-orders/data/mock-order-store.ts');
const { buildOverview, summarizeDay } = await import('../src/features/admin-overview/domain/overview.ts');
const { pageOf } = await import('../src/features/admin-orders/domain/orders.ts');
const { cairoToday } = await import('../src/features/orders/domain/history.ts');
const { ROWS, order, OVERVIEW_ORDERS, TODAY, COMMISSION, overview, overviewState, rowsBehind, ordersLinks, dayOf } =
  await import('./harness/drill.ts');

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
