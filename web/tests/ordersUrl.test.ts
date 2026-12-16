import assert from 'node:assert/strict';
import test from 'node:test';
import { ordersHref } from '../src/components/ui/admin-links.ts';
import { ordersFromUrl, urlNarrowsOrders } from '../src/features/admin-orders/presentation/orders-url.ts';

test('a day link writes both ends of the day and the orders screen reads them back', () => {
  const href = ordersHref({ from: '2026-12-01', to: '2026-12-01' });
  assert.equal(href, '/admin/orders/?from=2026-12-01&to=2026-12-01');
  const read = ordersFromUrl(href.slice(href.indexOf('?')));
  assert.deepEqual(read, {
    search: { from: '2026-12-01', to: '2026-12-01', fulfilment: null, query: '' },
    statusCode: null,
    held: false,
    dropped: false,
  });
});

test('an order number link reads back as the search text', () => {
  const href = ordersHref({ q: 'MK-1042' });
  const read = ordersFromUrl(href.slice(href.indexOf('?')));
  assert.equal(read.search.query, 'MK-1042');
  assert.equal(read.search.from, '');
});

test('a status link keeps the code, and no link means every status', () => {
  assert.equal(ordersFromUrl('?status=ready').statusCode, 'ready');
  assert.equal(ordersFromUrl('').statusCode, null);
  assert.equal(ordersFromUrl('?status=').statusCode, null);
});

test('nothing that is not a filter gets through, and the screen is told it was dropped', () => {
  const read = ordersFromUrl('?from=1%2F12%2F2026&to=yesterday&fulfilment=drone&q=%20%20');
  assert.equal(read.dropped, true);
  assert.equal(read.search.from, '');
  assert.equal(read.search.to, '');
  assert.equal(read.search.fulfilment, null);
  assert.equal(read.search.query, '');
  assert.equal(urlNarrowsOrders(read), false);
});

test('the search text is cut where the server cuts it, and the screen is told', () => {
  const long = 'x'.repeat(200);
  const read = ordersFromUrl(`?q=${long}`);
  assert.equal(read.search.query.length, 64);
  assert.equal(read.dropped, true, 'a cut search was sent without saying it was changed');
  assert.equal(ordersFromUrl('?q=short').dropped, false, 'a search that fits was reported as changed');
});

test('a plain orders link carries no query string', () => {
  assert.equal(ordersHref({}), '/admin/orders/');
});

test('a held link opens the held list, and only when it says 1', () => {
  // 0201: the dashboard figure for orders waiting on a call links here
  const href = ordersHref({ held: true });
  assert.equal(href, '/admin/orders/?held=1');
  const read = ordersFromUrl(href.slice(href.indexOf('?')));
  assert.equal(read.held, true);
  assert.equal(read.dropped, false);
  // a figure that is not about held orders must not send anyone to a held list
  assert.equal(ordersHref({ held: false }), '/admin/orders/');
  assert.equal(ordersFromUrl('').held, false);
  assert.equal(ordersFromUrl('?held=0').held, false);
  // a value this screen cannot read is dropped, not guessed at
  assert.equal(ordersFromUrl('?held=yes').dropped, true);
});
