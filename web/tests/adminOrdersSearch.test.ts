import assert from 'node:assert/strict';
import { test } from 'node:test';
import { pageOf, type AdminOrderRow } from '../src/features/admin-orders/domain/orders.ts';
import {
  NO_SEARCH,
  isSearching,
  matchesSearch,
  normalizeQuery,
  periodReversed,
} from '../src/features/admin-orders/domain/orders-search.ts';

const row = (id: string, code: string, placedAt: string, name: string, phone: string, fulfilment: 'delivery' | 'pickup' = 'delivery') =>
  ({ id, code, placedAt, statusCode: 'placed', fulfilment, customer: { name, phone } }) as AdminOrderRow;

const rows = [
  row('a', 'MK-1A2B3C', '2026-12-03T21:30:00Z', 'Mona Adel', '01000000011', 'pickup'),
  row('b', 'MK-4D5E6F', '2026-12-04T10:00:00Z', 'Omar_100%', '01000000012'),
  row('c', 'MK-7A8B9C', '2026-12-04T22:30:00Z', 'Sara', '01000000013'),
];

test('empty search matches everything', () => {
  assert.equal(isSearching(NO_SEARCH), false);
  assert.equal(rows.filter((r) => matchesSearch(r, NO_SEARCH)).length, 3);
});

test('text matches number, name and phone, any case; % and _ are plain text', () => {
  const ids = (query: string) => rows.filter((r) => matchesSearch(r, { ...NO_SEARCH, query })).map((r) => r.id);
  assert.deepEqual(ids('mk-4d'), ['b']);
  assert.deepEqual(ids('MONA'), ['a']);
  assert.deepEqual(ids('0000013'), ['c']);
  assert.deepEqual(ids('omar_1'), ['b']);
  assert.deepEqual(ids('omarX1'), []);
  assert.deepEqual(ids('%'), ['b']);
});

test('the number the app shows can be pasted as it reads: a leading # is stripped', () => {
  const ids = (query: string) => rows.filter((r) => matchesSearch(r, { ...NO_SEARCH, query })).map((r) => r.id);
  // The app prints "Order #MK-1A2B3C"; support pastes exactly that.
  assert.deepEqual(ids('#MK-1A2B3C'), ['a']);
  assert.deepEqual(ids('  #mk-4d  '), ['b']);
  assert.deepEqual(ids('# MK-7A8B9C'), ['c']);
  // The same strip is what the server is sent, so its ^mk-[0-9]+ branch matches.
  assert.equal(normalizeQuery(' #MK-000123 '), 'MK-000123');
  assert.equal(normalizeQuery('# MK-000123'), 'MK-000123');
  assert.equal(normalizeQuery('MK-000123'), 'MK-000123');
  assert.equal(normalizeQuery('  '), '');
  assert.equal(normalizeQuery('#'), '');
  // A "#" alone is not a search, so the plain page read is still used.
  assert.equal(isSearching({ ...NO_SEARCH, query: '#' }), false);
  assert.equal(isSearching({ ...NO_SEARCH, query: '#MK-1A2B3C' }), true);
});

test('period is in Cairo days, both ends inclusive', () => {
  // 21:30Z on Dec 3 is 23:30 Cairo (UTC+2); 22:30Z on Dec 4 is 00:30 Dec 5.
  const ids = (from: string, to: string) =>
    rows.filter((r) => matchesSearch(r, { ...NO_SEARCH, from, to })).map((r) => r.id);
  assert.deepEqual(ids('2026-12-03', '2026-12-03'), ['a']);
  assert.deepEqual(ids('2026-12-04', '2026-12-04'), ['b']);
  assert.deepEqual(ids('2026-12-05', ''), ['c']);
  assert.deepEqual(ids('', '2026-12-04'), ['a', 'b']);
});

test('fulfilment filter and reversed period', () => {
  assert.deepEqual(rows.filter((r) => matchesSearch(r, { ...NO_SEARCH, fulfilment: 'pickup' })).map((r) => r.id), ['a']);
  assert.equal(periodReversed({ ...NO_SEARCH, from: '2026-12-05', to: '2026-12-04' }), true);
  assert.equal(periodReversed({ ...NO_SEARCH, from: '2026-12-04', to: '2026-12-04' }), false);
});

test('pageOf applies the search before paging', () => {
  const page = pageOf(rows, { statusCode: null, cursor: null, size: 1, search: { ...NO_SEARCH, query: 'mk-' } });
  assert.equal(page.rows.length, 1);
  assert.notEqual(page.nextCursor, null);
  assert.equal(pageOf(rows, { statusCode: null, cursor: null, size: 5, search: { ...NO_SEARCH, query: 'zz' } }).rows.length, 0);
});
