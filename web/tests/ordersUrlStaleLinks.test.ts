// Wave 1, the filters a link may carry, at the level that needs no browser.
// The address bar's own read is covered in ui.test.ts (jsdom).
import assert from 'node:assert/strict';
import { test } from 'node:test';

const { ordersHref } = await import('../src/components/ui/admin-links.ts');
const { ordersFromUrl, urlNarrowsOrders } = await import('../src/features/admin-orders/presentation/orders-url.ts');

test('a day link carries that Cairo day at both ends and nothing else', () => {
  const href = ordersHref({ from: '2026-12-01', to: '2026-12-01' });
  assert.equal(href, '/admin/orders/?from=2026-12-01&to=2026-12-01');
  const read = ordersFromUrl(href.slice(href.indexOf('?')));
  assert.equal(read.search.from, '2026-12-01');
  assert.equal(read.search.to, '2026-12-01');
  assert.equal(read.statusCode, null);
  assert.equal(urlNarrowsOrders(read), true);
});

test('a delivered link carries the status, and the orders screen reads it back', () => {
  const href = ordersHref({ from: '2026-12-01', to: '2026-12-01', status: 'delivered' });
  assert.equal(ordersFromUrl(href.slice(href.indexOf('?'))).statusCode, 'delivered');
});

test('an order number link becomes the search text', () => {
  assert.equal(ordersFromUrl('?q=MK-1042').search.query, 'MK-1042');
});

test('values the screen cannot use are dropped, never shown as a filter', () => {
  const read = ordersFromUrl('?from=1%2F12%2F2026&to=yesterday&fulfilment=drone&q=%20%20');
  assert.deepEqual(read.search, { from: '', to: '', fulfilment: null, query: '' });
  assert.equal(urlNarrowsOrders(read), false);
});

test('the search text is cut where the server cuts it', () => {
  assert.equal(ordersFromUrl(`?q=${'x'.repeat(200)}`).search.query.length, 64);
});

test('a plain link narrows nothing', () => {
  assert.equal(ordersHref({}), '/admin/orders/');
  assert.equal(urlNarrowsOrders(ordersFromUrl('')), false);
});
