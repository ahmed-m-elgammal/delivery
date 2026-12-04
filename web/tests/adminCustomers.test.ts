import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  hasNext,
  hasPrevious,
  pageEnd,
  pageStart,
  parseCustomersPage,
} from '../src/features/admin-customers/domain/customers.ts';
import { arCustomers } from '../src/i18n/ar-customers.ts';
import { enCustomers } from '../src/i18n/en-customers.ts';

const raw = {
  flag_at: 2,
  window_days: '90',
  total: 30,
  limit: 25,
  offset: 25,
  rows: [
    {
      id: 'c1',
      name: ' Alice ',
      email: 'a@x.test',
      phone: null,
      orders: '3',
      delivered: 1,
      lost: 1,
      open: 1,
      last_order_at: '2026-12-03T10:00:00Z',
      refusals: 2,
      refusals_total: 4,
      last_refusal_at: null,
      flagged: true,
      is_blocked: false,
    },
    { id: 'c2', orders: -1, refusals: 'x' },
  ],
};

test('a page parses, trims and coerces what the server sends', () => {
  const page = parseCustomersPage(raw);
  assert.equal(page.flagAt, 2);
  assert.equal(page.windowDays, 90);
  assert.equal(page.total, 30);
  assert.equal(page.rows[0]?.name, 'Alice');
  assert.equal(page.rows[0]?.orders, 3);
  assert.equal(page.rows[0]?.flagged, true);
  assert.equal(page.rows[0]?.phone, '');
  assert.equal(page.rows[1]?.orders, 0);
  assert.equal(page.rows[1]?.refusals, 0);
  assert.equal(page.rows[1]?.flagged, false);
});

test('an empty or missing answer is an empty page', () => {
  const page = parseCustomersPage(null);
  assert.equal(page.rows.length, 0);
  assert.equal(page.limit, 25);
  assert.equal(pageStart(page), 0);
  assert.equal(pageEnd(page), 0);
  assert.equal(hasNext(page), false);
  assert.equal(hasPrevious(page), false);
});

test('paging reads the range and the neighbours from offset and total', () => {
  const page = parseCustomersPage(raw);
  assert.equal(pageStart(page), 26);
  assert.equal(pageEnd(page), 27);
  assert.equal(hasPrevious(page), true);
  assert.equal(hasNext(page), true);
  const last = parseCustomersPage({ ...raw, total: 27 });
  assert.equal(hasNext(last), false);
});

test('English and Arabic carry the same customer keys', () => {
  assert.deepEqual(Object.keys(enCustomers).sort(), Object.keys(arCustomers).sort());
});
